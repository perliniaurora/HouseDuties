import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupSyncService(db: firestore);
  });

  final kitchenTasks = [
    const CleaningTask(name: 'Sweep floor'),
    const CleaningTask(name: 'Wash dishes'),
  ];

  Future<void> createGroup({
    String groupId = 'group-1',
    Map<String, dynamic>? cleaningTasks,
  }) async {
    await firestore.collection('groups').doc(groupId).set({
      'cleaningTasks':
          cleaningTasks ??
          {
            'Kitchen': kitchenTasks.map((task) => task.toJson()).toList(),
            'Bathroom': [const CleaningTask(name: 'Clean sink').toJson()],
          },
    });
  }

  Future<Map<String, dynamic>> readTasks() async {
    final data = (await firestore.collection('groups').doc('group-1').get())
        .data()!;
    return Map<String, dynamic>.from(data['cleaningTasks'] as Map);
  }

  group('updateCleaningRoomTasks', () {
    test('replaces room tasks when the expected snapshot matches', () async {
      await createGroup();

      await service.updateCleaningRoomTasks(
        'group-1',
        'Kitchen',
        expected: kitchenTasks,
        proposed: const [CleaningTask(name: 'Mop floor')],
      );

      final rooms = await readTasks();

      expect(rooms['Kitchen'], [
        const CleaningTask(name: 'Mop floor').toJson(),
      ]);
      expect(rooms['Bathroom'], [
        const CleaningTask(name: 'Clean sink').toJson(),
      ]);
    });

    test('appends a task when append is true', () async {
      await createGroup();

      await service.updateCleaningRoomTasks(
        'group-1',
        'Kitchen',
        expected: kitchenTasks,
        proposed: [
          ...kitchenTasks,
          const CleaningTask(name: 'Mop floor'),
        ],
        append: true,
      );

      final rooms = await readTasks();

      expect(rooms['Kitchen'], [
        ...kitchenTasks.map((task) => task.toJson()),
        const CleaningTask(name: 'Mop floor').toJson(),
      ]);
    });

    test('rejects changes when the expected snapshot is outdated', () async {
      await createGroup();

      await expectLater(
        service.updateCleaningRoomTasks(
          'group-1',
          'Kitchen',
          expected: const [CleaningTask(name: 'Old task')],
          proposed: const [CleaningTask(name: 'New task')],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects append when existing tasks changed', () async {
      await createGroup();

      await expectLater(
        service.updateCleaningRoomTasks(
          'group-1',
          'Kitchen',
          expected: const [CleaningTask(name: 'Old task')],
          proposed: const [
            CleaningTask(name: 'Old task'),
            CleaningTask(name: 'New task'),
          ],
          append: true,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects changes when the room no longer exists', () async {
      await createGroup();

      await expectLater(
        service.updateCleaningRoomTasks(
          'group-1',
          'Bedroom',
          expected: const [],
          proposed: const [CleaningTask(name: 'Vacuum')],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('preserves unknown fields in unrelated rooms', () async {
      await createGroup(
        cleaningTasks: {
          'Kitchen': kitchenTasks.map((task) => task.toJson()).toList(),
          'Bathroom': [
            {
              'name': 'Clean sink',
              'isCompleted': false,
              'customField': 'preserve-me',
            },
          ],
        },
      );

      await service.updateCleaningRoomTasks(
        'group-1',
        'Kitchen',
        expected: kitchenTasks,
        proposed: const [CleaningTask(name: 'Mop floor')],
      );

      final rooms = await readTasks();
      final bathroom = rooms['Bathroom'] as List;

      expect(bathroom.single['customField'], 'preserve-me');
    });

    test('rejects malformed task data', () async {
      await createGroup(
        cleaningTasks: {
          'Kitchen': [
            {'name': 123},
          ],
        },
      );

      await expectLater(
        service.updateCleaningRoomTasks(
          'group-1',
          'Kitchen',
          expected: const [],
          proposed: const [],
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
