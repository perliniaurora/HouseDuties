import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/services/storage.dart';
import 'package:house_duties/services/sync_service.dart';

const _old = HomeGroup(id: 'old', name: 'Old home', location: 'Parma');
const _joined = HomeGroup(id: 'joined', name: 'Joined home', location: 'Milan');

class _FakeSync implements GroupSyncService {
  final events = StreamController<List<HomeGroup>>();
  bool acceptJoin = true;

  @override
  Stream<List<HomeGroup>> watchGroupsForUser(String uid) => events.stream;

  @override
  Future<bool> joinGroupById({
    required String groupId,
    required String uid,
    String? displayName,
  }) async => acceptJoin;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  for (final alreadyMember in [false, true]) {
    test(
      'Join waits for actual group details (existing group: $alreadyMember)',
      () async {
        final dir = await Directory.systemTemp.createTemp('join-test-');
        final storage = await AppStorage.load(File('${dir.path}/user.json'));
        final sync = _FakeSync();
        final container = ProviderContainer(
          overrides: [
            storageProvider.overrideWithValue(storage),
            syncServiceProvider.overrideWithValue(sync),
            currentUserIdProvider.overrideWithValue('uid'),
            currentUserDisplayNameProvider.overrideWithValue('Test user'),
          ],
        );
        try {
          expect(
            container.read(homeGroupsProvider).syncStatus,
            GroupSyncStatus.loading,
          );
          sync.events.add(alreadyMember ? [_old] : []);
          await _flush();
          final notifier = container.read(homeGroupsProvider.notifier);
          expect(
            container.read(homeGroupsProvider).syncStatus,
            GroupSyncStatus.ready,
          );

          expect(await notifier.joinGroup('joined'), isTrue);
          // No empty-name placeholder, no premature Home access.
          final before = container.read(homeGroupsProvider);
          expect(before.activeGroup?.id, alreadyMember ? 'old' : null);
          expect(before.groups.any((group) => group.id == 'joined'), isFalse);

          sync.events.add([if (alreadyMember) _old, _joined]);
          await _flush();
          expect(
            container.read(homeGroupsProvider).activeGroup?.name,
            'Joined home',
          );
          expect(
            container.read(homeGroupsProvider).activeGroup?.location,
            'Milan',
          );
          expect(container.read(homeGroupsProvider).activeGroup?.id, 'joined');

          // A refresh must not revert the selected joined group.
          sync.events.add([if (alreadyMember) _old, _joined]);
          await _flush();
          expect(container.read(homeGroupsProvider).activeGroup?.id, 'joined');

          // An unsuccessful invite never adds or selects a fake group.
          sync.acceptJoin = false;
          expect(await notifier.joinGroup('missing'), isFalse);
          expect(container.read(homeGroupsProvider).activeGroup?.id, 'joined');
        } finally {
          container.dispose();
          await sync.events.close();
          // Wait for the queued writes issued by the notifier before cleanup.
          await storage.write('testComplete', true);
          await dir.delete(recursive: true);
        }
      },
    );
  }
}
