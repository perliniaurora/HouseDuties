import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/cleaning_tasks_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/shopping_data_provider.dart';
import 'package:house_duties/services/storage.dart';
import 'package:house_duties/services/sync_service.dart';

const group = HomeGroup(id: 'group-1', name: 'House', location: 'Rome');

class MemoryStorage extends AppStorage {
  MemoryStorage() : super(File('memory'), {});
}

class TestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() => const HomeGroupsState(
    groups: [group],
    activeGroup: group,
    syncStatus: GroupSyncStatus.ready,
  );
}

void main() {
  late FakeFirebaseFirestore firestore;
  late ProviderContainer container;

  Future<void> setup({Map<String, dynamic>? rooms}) async {
    firestore = FakeFirebaseFirestore();

    await firestore.collection('groups').doc(group.id).set({
      'cleaningTasks':
          rooms ??
          {
            'Kitchen': [
              const CleaningTask(name: 'Sweep').toJson(),
              const CleaningTask(name: 'Wash dishes').toJson(),
            ],
            'Bathroom': [const CleaningTask(name: 'Clean sink').toJson()],
          },
    });

    container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(MemoryStorage()),
        syncServiceProvider.overrideWithValue(GroupSyncService(db: firestore)),
        homeGroupsProvider.overrideWith(TestGroups.new),
      ],
    );

    container.listen(cleaningTasksProvider, (_, __) {});
    await container.read(cleaningTasksForGroupProvider(group.id).future);
    container.read(cleaningTasksProvider);
  }

  tearDown(() {
    container.dispose();
  });

  Future<Map<String, dynamic>> savedRooms() async {
    final doc = await firestore.collection('groups').doc(group.id).get();
    return Map<String, dynamic>.from(doc.data()!['cleaningTasks'] as Map);
  }

  test('loads rooms and returns an empty map for an unknown group', () async {
    await setup();

    final notifier = container.read(cleaningTasksProvider.notifier);

    expect(notifier.roomsFor(group), contains('Kitchen'));
    expect(
      notifier.roomsFor(
        const HomeGroup(id: 'missing', name: 'Missing', location: ''),
      ),
      isEmpty,
    );
  });

  test('imports suggested tasks', () async {
    await setup(rooms: {});

    final count = await container
        .read(cleaningTasksProvider.notifier)
        .importSuggestedTasks(group);

    expect(count, 15);
    expect(
      (await savedRooms()).keys,
      containsAll(['Kitchen', 'Bathroom', 'Living Room', 'Balcony']),
    );
  });

  test('creates a custom room and task', () async {
    await setup(rooms: {});

    final count = await container
        .read(cleaningTasksProvider.notifier)
        .createCustomTask(
          group,
          roomName: ' Bedroom ',
          taskName: ' Make the bed ',
          createRoom: true,
        );

    expect(count, 1);
    final rooms = await savedRooms();
    expect(rooms['Bedroom'], [
      {'name': 'Make the bed', 'isCompleted': false},
    ]);
  });

  test('adds a room and rejects a duplicate room', () async {
    await setup();

    final notifier = container.read(cleaningTasksProvider.notifier);

    expect(await notifier.addRoom(group, '  Office  '), isTrue);
    expect(await notifier.addRoom(group, 'office'), isFalse);

    expect((await savedRooms()).containsKey('Office'), isTrue);
  });

  test('adds a task and trims its name', () async {
    await setup();

    await container
        .read(cleaningTasksProvider.notifier)
        .addTask(group, 'Kitchen', '  Clean windows  ');

    final rooms = await savedRooms();
    final tasks = rooms['Kitchen'] as List;

    expect(tasks.last['name'], 'Clean windows');
  });

  test('ignores an empty task name', () async {
    await setup();

    await container
        .read(cleaningTasksProvider.notifier)
        .addTask(group, 'Kitchen', '   ');

    expect((await savedRooms())['Kitchen'], hasLength(2));
  });

  test('sets task completion', () async {
    await setup();

    await container
        .read(cleaningTasksProvider.notifier)
        .setTaskCompleted(group, 'Kitchen', 0, true);

    final tasks = (await savedRooms())['Kitchen'] as List;
    expect(tasks.first['isCompleted'], isTrue);
  });

  test('throws when completing a task with an invalid index', () async {
    await setup();

    await expectLater(
      container
          .read(cleaningTasksProvider.notifier)
          .setTaskCompleted(group, 'Kitchen', 10, true),
      throwsStateError,
    );
  });

  test('renames a task and reports success', () async {
    await setup();

    final result = await container
        .read(cleaningTasksProvider.notifier)
        .renameTask(group, 'Kitchen', 0, 'Sweep', '  Mop floor  ');

    expect(result, isTrue);
    expect((await savedRooms())['Kitchen'].first['name'], 'Mop floor');
  });

  test('ignores an empty task rename', () async {
    await setup();

    final result = await container
        .read(cleaningTasksProvider.notifier)
        .renameTask(group, 'Kitchen', 0, 'Sweep', '  ');

    expect(result, isFalse);
    expect((await savedRooms())['Kitchen'].first['name'], 'Sweep');
  });

  test('rejects renaming a task that changed concurrently', () async {
    await setup();

    await expectLater(
      container
          .read(cleaningTasksProvider.notifier)
          .renameTask(group, 'Kitchen', 0, 'Old name', 'New name'),
      throwsStateError,
    );
  });

  test('deletes a task', () async {
    await setup();

    await container
        .read(cleaningTasksProvider.notifier)
        .deleteTask(group, 'Kitchen', 0);

    final tasks = (await savedRooms())['Kitchen'] as List;
    expect(tasks, hasLength(1));
    expect(tasks.single['name'], 'Wash dishes');
  });

  test('throws when deleting a task with an invalid index', () async {
    await setup();

    await expectLater(
      container
          .read(cleaningTasksProvider.notifier)
          .deleteTask(group, 'Kitchen', 10),
      throwsStateError,
    );
  });

  test('throws when room tasks have not loaded', () async {
    await setup();

    expect(
      () => container
          .read(cleaningTasksProvider.notifier)
          .addTask(
            const HomeGroup(id: 'missing', name: 'Missing', location: ''),
            'Kitchen',
            'Task',
          ),
      throwsStateError,
    );
  });
}
