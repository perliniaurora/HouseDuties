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

const _first = HomeGroup(id: 'group-1', name: 'First home', location: 'Parma');

const _second = HomeGroup(
  id: 'group-2',
  name: 'Second home',
  location: 'Milano',
);

const _third = HomeGroup(id: 'group-3', name: 'Third home', location: 'Roma');

const _created = HomeGroup(
  id: 'group-created',
  name: 'New home',
  location: 'Napoli',
);

class _FakeSync implements GroupSyncService {
  final events = StreamController<List<HomeGroup>>();

  String? createdUid;
  String? createdName;
  String? createdLocation;
  String? creatorDisplayName;

  String? updatedId;
  String? updatedName;
  String? updatedLocation;

  String? deletedId;

  HomeGroup groupToCreate = _created;

  bool throwOnCreate = false;
  bool throwOnUpdate = false;
  bool throwOnDelete = false;

  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;

  @override
  Stream<List<HomeGroup>> watchGroupsForUser(String uid) {
    return events.stream;
  }

  @override
  Future<HomeGroup> createGroup({
    required String uid,
    required String name,
    required String location,
    String? creatorDisplayName,
  }) async {
    createCalls++;
    createdUid = uid;
    createdName = name;
    createdLocation = location;
    this.creatorDisplayName = creatorDisplayName;

    if (throwOnCreate) {
      throw Exception('Create failed');
    }

    return groupToCreate;
  }

  @override
  Future<void> updateGroup({
    required String groupId,
    required String name,
    required String location,
  }) async {
    updateCalls++;
    updatedId = groupId;
    updatedName = name;
    updatedLocation = location;

    if (throwOnUpdate) {
      throw Exception('Update failed');
    }
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    deleteCalls++;
    deletedId = groupId;

    if (throwOnDelete) {
      throw Exception('Delete failed');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

class _Harness {
  final Directory directory;
  final AppStorage storage;
  final _FakeSync sync;
  final ProviderContainer container;

  _Harness._(this.directory, this.storage, this.sync, this.container);

  static Future<_Harness> create() async {
    final directory = await Directory.systemTemp.createTemp(
      'home-groups-provider-test-',
    );

    final storage = await AppStorage.load(File('${directory.path}/user.json'));

    final sync = _FakeSync();

    final container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(storage),
        syncServiceProvider.overrideWithValue(sync),
        currentUserIdProvider.overrideWithValue('test-uid'),
        currentUserDisplayNameProvider.overrideWithValue('Test User'),
      ],
    );

    return _Harness._(directory, storage, sync, container);
  }

  Future<void> makeReady([List<HomeGroup> groups = const []]) async {
    // Initialize the provider and subscribe to the stream before emitting.
    container.read(homeGroupsProvider);
    await _flush();
    sync.events.add(groups);
    await _flush();
  }

  Future<void> dispose() async {
    container.dispose();
    await sync.events.close();

    // Attende le scritture asincrone avviate dal provider.
    await storage.write('testComplete', true);

    await directory.delete(recursive: true);
  }
}

void main() {
  group('HomeGroupsNotifier - addGroup', () {
    test(
      'starts in loading state and becomes ready after stream event',
      () async {
        final h = await _Harness.create();

        try {
          expect(
            h.container.read(homeGroupsProvider).syncStatus,
            GroupSyncStatus.loading,
          );

          await h.makeReady([_first]);

          final state = h.container.read(homeGroupsProvider);

          expect(state.syncStatus, GroupSyncStatus.ready);
          expect(state.groups, [_first]);
          expect(state.activeGroup, _first);
        } finally {
          await h.dispose();
        }
      },
    );

    test(
      'creates a group using trimmed values and display name fallback',
      () async {
        final h = await _Harness.create();

        try {
          await h.makeReady([_first]);

          await h.container
              .read(homeGroupsProvider.notifier)
              .addGroup('  New home  ', '  Napoli  ');

          expect(h.sync.createCalls, 1);
          expect(h.sync.createdUid, 'test-uid');
          expect(h.sync.createdName, 'New home');
          expect(h.sync.createdLocation, 'Napoli');
          expect(h.sync.creatorDisplayName, 'Test User');

          final state = h.container.read(homeGroupsProvider);

          expect(state.groups, [_first, _created]);
          expect(state.activeGroup, _created);
        } finally {
          await h.dispose();
        }
      },
    );

    test('does not create a group when name or location is empty', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first]);

        final notifier = h.container.read(homeGroupsProvider.notifier);

        await notifier.addGroup('', 'Napoli');
        await notifier.addGroup('   ', 'Napoli');
        await notifier.addGroup('New home', '');
        await notifier.addGroup('New home', '   ');

        expect(h.sync.createCalls, 0);
        expect(h.container.read(homeGroupsProvider).groups, [_first]);
      } finally {
        await h.dispose();
      }
    });

    test(
      'throws when creating a group before synchronization is ready',
      () async {
        final h = await _Harness.create();

        try {
          final notifier = h.container.read(homeGroupsProvider.notifier);

          await expectLater(
            notifier.addGroup('New home', 'Napoli'),
            throwsA(isA<StateError>()),
          );

          expect(h.sync.createCalls, 0);
        } finally {
          await h.dispose();
        }
      },
    );

    test('replaces an existing group with the same id', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first, _second]);

        h.sync.groupToCreate = const HomeGroup(
          id: 'group-1',
          name: 'Updated home',
          location: 'Bologna',
        );

        await h.container
            .read(homeGroupsProvider.notifier)
            .addGroup('Updated home', 'Bologna');

        final state = h.container.read(homeGroupsProvider);

        expect(state.groups.length, 2);
        expect(state.groups.map((g) => g.id), ['group-2', 'group-1']);

        final updated = state.groups.firstWhere(
          (group) => group.id == 'group-1',
        );

        expect(updated.name, 'Updated home');
        expect(updated.location, 'Bologna');
        expect(state.activeGroup?.id, 'group-1');
      } finally {
        await h.dispose();
      }
    });

    test('propagates creation errors without changing the state', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first]);

        h.sync.throwOnCreate = true;

        await expectLater(
          h.container
              .read(homeGroupsProvider.notifier)
              .addGroup('New home', 'Napoli'),
          throwsException,
        );

        expect(h.container.read(homeGroupsProvider).groups, [_first]);
      } finally {
        await h.dispose();
      }
    });
  });

  group('HomeGroupsNotifier - selectGroup', () {
    test('selects an existing group', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first, _second]);

        h.container.read(homeGroupsProvider.notifier).selectGroup(_second);

        expect(h.container.read(homeGroupsProvider).activeGroup, _second);
      } finally {
        await h.dispose();
      }
    });

    test('does not select a group that is not in the list', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first, _second]);

        const unknown = HomeGroup(
          id: 'unknown',
          name: 'Unknown',
          location: 'Unknown',
        );

        h.container.read(homeGroupsProvider.notifier).selectGroup(unknown);

        expect(h.container.read(homeGroupsProvider).activeGroup, _first);
      } finally {
        await h.dispose();
      }
    });

    test('does not select a group before synchronization is ready', () async {
      final h = await _Harness.create();

      try {
        final notifier = h.container.read(homeGroupsProvider.notifier);

        notifier.selectGroup(_first);

        expect(
          h.container.read(homeGroupsProvider).syncStatus,
          GroupSyncStatus.loading,
        );
        expect(h.container.read(homeGroupsProvider).activeGroup, isNull);
      } finally {
        await h.dispose();
      }
    });
  });

  group('HomeGroupsNotifier - updateGroup', () {
    test('updates an active group using trimmed values', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first, _second]);

        await h.container
            .read(homeGroupsProvider.notifier)
            .updateGroup(
              _first,
              name: '  Updated home  ',
              location: '  Bologna  ',
            );

        expect(h.sync.updateCalls, 1);
        expect(h.sync.updatedId, 'group-1');
        expect(h.sync.updatedName, 'Updated home');
        expect(h.sync.updatedLocation, 'Bologna');

        final state = h.container.read(homeGroupsProvider);

        expect(state.groups.first.name, 'Updated home');
        expect(state.groups.first.location, 'Bologna');
        expect(state.activeGroup?.name, 'Updated home');
        expect(state.activeGroup?.location, 'Bologna');
      } finally {
        await h.dispose();
      }
    });

    test(
      'updates a non-active group without changing the active group',
      () async {
        final h = await _Harness.create();

        try {
          await h.makeReady([_first, _second]);

          await h.container
              .read(homeGroupsProvider.notifier)
              .updateGroup(_second, name: 'Renamed second', location: 'Torino');

          final state = h.container.read(homeGroupsProvider);

          expect(state.groups[1].name, 'Renamed second');
          expect(state.groups[1].location, 'Torino');
          expect(state.activeGroup, _first);
        } finally {
          await h.dispose();
        }
      },
    );

    test('ignores invalid update values', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first]);

        final notifier = h.container.read(homeGroupsProvider.notifier);

        await notifier.updateGroup(_first, name: '', location: 'Napoli');

        await notifier.updateGroup(_first, name: 'New name', location: '   ');

        await notifier.updateGroup(
          const HomeGroup(name: 'No id', location: 'Napoli'),
          name: 'New name',
          location: 'Napoli',
        );

        expect(h.sync.updateCalls, 0);
        expect(h.container.read(homeGroupsProvider).groups, [_first]);
      } finally {
        await h.dispose();
      }
    });

    test('propagates update errors without changing local state', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first]);

        h.sync.throwOnUpdate = true;

        await expectLater(
          h.container
              .read(homeGroupsProvider.notifier)
              .updateGroup(_first, name: 'Updated', location: 'Bologna'),
          throwsException,
        );

        expect(h.container.read(homeGroupsProvider).groups, [_first]);
      } finally {
        await h.dispose();
      }
    });
  });

  group('HomeGroupsNotifier - deleteGroup', () {
    test(
      'deletes the active group and selects the first remaining group',
      () async {
        final h = await _Harness.create();

        try {
          await h.makeReady([_first, _second, _third]);

          await h.container
              .read(homeGroupsProvider.notifier)
              .deleteGroup(_first);

          expect(h.sync.deleteCalls, 1);
          expect(h.sync.deletedId, 'group-1');

          final state = h.container.read(homeGroupsProvider);

          expect(state.groups, [_second, _third]);
          expect(state.activeGroup, _second);
        } finally {
          await h.dispose();
        }
      },
    );

    test(
      'deletes a non-active group without changing the active group',
      () async {
        final h = await _Harness.create();

        try {
          await h.makeReady([_first, _second, _third]);

          await h.container
              .read(homeGroupsProvider.notifier)
              .deleteGroup(_second);

          final state = h.container.read(homeGroupsProvider);

          expect(state.groups, [_first, _third]);
          expect(state.activeGroup, _first);
        } finally {
          await h.dispose();
        }
      },
    );

    test('sets active group to null when the last group is deleted', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first]);

        await h.container.read(homeGroupsProvider.notifier).deleteGroup(_first);

        final state = h.container.read(homeGroupsProvider);

        expect(state.groups, isEmpty);
        expect(state.activeGroup, isNull);
      } finally {
        await h.dispose();
      }
    });

    test('ignores deletion of a group without an id', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first]);

        await h.container
            .read(homeGroupsProvider.notifier)
            .deleteGroup(const HomeGroup(name: 'No id', location: 'Napoli'));

        expect(h.sync.deleteCalls, 0);
        expect(h.container.read(homeGroupsProvider).groups, [_first]);
      } finally {
        await h.dispose();
      }
    });

    test('propagates deletion errors without changing local state', () async {
      final h = await _Harness.create();

      try {
        await h.makeReady([_first, _second]);

        h.sync.throwOnDelete = true;

        await expectLater(
          h.container.read(homeGroupsProvider.notifier).deleteGroup(_first),
          throwsException,
        );

        expect(h.container.read(homeGroupsProvider).groups, [_first, _second]);
      } finally {
        await h.dispose();
      }
    });
  });
}
