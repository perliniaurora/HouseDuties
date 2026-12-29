import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/models/shopping_group_data.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/providers/shopping_data_provider.dart';
import 'package:house_duties/providers/shopping_repayments_provider.dart';
import 'package:house_duties/services/sync_service.dart';
import 'package:house_duties/models/shopping_repayment.dart';

const groupA = HomeGroup(id: 'group-a', name: 'House A', location: 'Parma');

const groupB = HomeGroup(id: 'group-b', name: 'House B', location: 'Milano');

const emptyGroup = HomeGroup(id: '', name: 'Invalid group', location: 'Rome');

const fromMember = GroupMember(uid: 'user-a', name: 'Aurora');
const toMember = GroupMember(uid: 'user-b', name: 'Bianca');

class _TestGroups extends HomeGroupsNotifier {
  final HomeGroupsState initialState;

  _TestGroups(this.initialState);

  @override
  HomeGroupsState build() => initialState;
}

class _FakeSyncService implements GroupSyncService {
  String? registeredGroupId;
  GroupMember? registeredFromMember;
  GroupMember? registeredToMember;
  int? registeredAmountCents;
  String? registeredByUid;
  int registerCalls = 0;

  @override
  Future<void> registerShoppingRepayment({
    required String groupId,
    required GroupMember fromMember,
    required GroupMember toMember,
    required int amountCents,
    required String recordedByUid,
  }) async {
    registerCalls++;
    registeredGroupId = groupId;
    registeredFromMember = fromMember;
    registeredToMember = toMember;
    registeredAmountCents = amountCents;
    registeredByUid = recordedByUid;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HomeGroupsState _state({
  List<HomeGroup> groups = const [],
  GroupSyncStatus status = GroupSyncStatus.ready,
}) {
  return HomeGroupsState(
    groups: groups,
    activeGroup: groups.isEmpty ? null : groups.first,
    syncStatus: status,
  );
}

ProviderContainer _container({
  required _FakeSyncService sync,
  HomeGroupsState? groupsState,
  String userId = 'current-user',
  Map<String, ShoppingGroupData> shoppingData = const {},
}) {
  final overrides = [
    syncServiceProvider.overrideWithValue(sync),
    homeGroupsProvider.overrideWith(() => _TestGroups(groupsState ?? _state())),
    currentUserIdProvider.overrideWithValue(userId),
  ];

  for (final entry in shoppingData.entries) {
    overrides.add(
      shoppingDataForGroupProvider(entry.key)
          .overrideWith((ref) => Stream.value(entry.value)),
    );
  }

  return ProviderContainer(overrides: overrides);
}

void main() {
  group('ShoppingRepaymentsNotifier - build', () {
    test('returns an empty map while groups are loading', () {
      final sync = _FakeSyncService();
      final container = _container(
        sync: sync,
        groupsState: _state(groups: [groupA], status: GroupSyncStatus.loading),
      );
      addTearDown(container.dispose);

      expect(container.read(shoppingRepaymentsProvider), isEmpty);
    });

    test('returns an empty map when no groups exist', () {
      final container = _container(sync: _FakeSyncService());
      addTearDown(container.dispose);

      expect(container.read(shoppingRepaymentsProvider), isEmpty);
    });

    test('ignores groups with an empty ID', () {
      final container = _container(
        sync: _FakeSyncService(),
        groupsState: _state(groups: [emptyGroup]),
      );
      addTearDown(container.dispose);

      expect(container.read(shoppingRepaymentsProvider), isEmpty);
    });

    test('creates an entry for each group with a valid ID', () {
      final container = _container(
        sync: _FakeSyncService(),
        groupsState: _state(groups: [groupB, emptyGroup, groupA]),
      );
      addTearDown(container.dispose);

      final result = container.read(shoppingRepaymentsProvider);

      expect(result.keys, unorderedEquals(['group-a', 'group-b']));
      expect(
        result.values,
        everyElement(isA<AsyncValue<List<ShoppingRepayment>>>()),
      );
    });

    test('loads repayments from the group shopping stream', () async {
      final data = ShoppingGroupData(items: const [], repayments: const []);

      final container = _container(
        sync: _FakeSyncService(),
        groupsState: _state(groups: [groupA]),
        shoppingData: {'group-a': data},
      );
      addTearDown(container.dispose);

      final subscription = container.listen(
        shoppingRepaymentsProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);

      await container.read(shoppingDataForGroupProvider('group-a').future);
      await Future<void>.delayed(Duration.zero);

      final result = container.read(shoppingRepaymentsProvider);

      expect(result['group-a']!.asData, isNotNull);
      expect(result['group-a']!.asData!.value, isEmpty);
    });
  });

  group('ShoppingRepaymentsNotifier - registerRepayment', () {
    test('registers a repayment with all supplied details', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync);
      addTearDown(container.dispose);

      await container
          .read(shoppingRepaymentsProvider.notifier)
          .registerRepayment(
            groupA,
            fromMember: fromMember,
            toMember: toMember,
            amountCents: 2500,
          );

      expect(sync.registerCalls, 1);
      expect(sync.registeredGroupId, 'group-a');
      expect(sync.registeredFromMember, fromMember);
      expect(sync.registeredToMember, toMember);
      expect(sync.registeredAmountCents, 2500);
      expect(sync.registeredByUid, 'current-user');
    });

    test('uses the currently authenticated user ID', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync, userId: 'another-user');
      addTearDown(container.dispose);

      await container
          .read(shoppingRepaymentsProvider.notifier)
          .registerRepayment(
            groupB,
            fromMember: toMember,
            toMember: fromMember,
            amountCents: 1000,
          );

      expect(sync.registeredByUid, 'another-user');
      expect(sync.registeredGroupId, 'group-b');
    });

    test('throws when the group ID is empty', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync);
      addTearDown(container.dispose);

      await expectLater(
        container
            .read(shoppingRepaymentsProvider.notifier)
            .registerRepayment(
              emptyGroup,
              fromMember: fromMember,
              toMember: toMember,
              amountCents: 1000,
            ),
        throwsA(isA<StateError>()),
      );

      expect(sync.registerCalls, 0);
    });
  });
}
