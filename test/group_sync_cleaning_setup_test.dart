import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupSyncService(db: firestore);
  });

  group('GroupSyncService - cleaning task setup', () {
    test('imports suggested tasks into an existing group', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {},
      });

      final added = await service.importSuggestedCleaningTasks('group-1');

      expect(added, greaterThan(0));

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      final rooms = data['cleaningTasks'] as Map;
      expect(rooms, isNotEmpty);

      for (final tasks in rooms.values) {
        expect(tasks, isA<List>());
        expect(tasks, isNotEmpty);
      }
    });

    test('does not duplicate suggested tasks on repeated imports', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {},
      });

      final firstImport = await service.importSuggestedCleaningTasks('group-1');
      final secondImport = await service.importSuggestedCleaningTasks(
        'group-1',
      );

      expect(firstImport, greaterThan(0));
      expect(secondImport, 0);
    });

    test('preserves custom tasks when importing suggestions', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {
          'My room': [
            {'name': 'Water plants', 'isCompleted': false},
          ],
        },
      });

      await service.importSuggestedCleaningTasks('group-1');

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      final rooms = data['cleaningTasks'] as Map;
      final customTasks = rooms['My room'] as List;

      expect(customTasks, hasLength(1));
      expect(customTasks.single['name'], 'Water plants');
    });

    test('throws when the group does not exist', () async {
      await expectLater(
        service.importSuggestedCleaningTasks('missing-group'),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects an empty group ID', () async {
      await expectLater(
        service.importSuggestedCleaningTasks('  '),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('creates a new room with its first custom task', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {},
      });

      final added = await service.createCustomCleaningTask(
        'group-1',
        roomName: 'Studio',
        taskName: 'Organize desk',
        createRoom: true,
      );

      expect(added, 1);

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      final rooms = data['cleaningTasks'] as Map;
      expect(rooms['Studio'], hasLength(1));
      expect(rooms['Studio'][0]['name'], 'Organize desk');
    });

    test('adds a custom task to an existing room', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {
          'Kitchen': [
            {'name': 'Wash dishes', 'isCompleted': false},
          ],
        },
      });

      final added = await service.createCustomCleaningTask(
        'group-1',
        roomName: 'Kitchen',
        taskName: 'Clean oven',
        createRoom: false,
      );

      expect(added, 1);

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      final rooms = data['cleaningTasks'] as Map;
      expect(rooms['Kitchen'], hasLength(2));
      expect(rooms['Kitchen'][1]['name'], 'Clean oven');
    });

    test('does not duplicate an existing custom task', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {
          'Kitchen': [
            {'name': 'Wash dishes', 'isCompleted': false},
          ],
        },
      });

      final added = await service.createCustomCleaningTask(
        'group-1',
        roomName: 'Kitchen',
        taskName: '  Wash dishes  ',
        createRoom: false,
      );

      expect(added, 0);
    });

    test('rejects creation of a room that already exists', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {'Kitchen': []},
      });

      await expectLater(
        service.createCustomCleaningTask(
          'group-1',
          roomName: ' kitchen ',
          taskName: 'Clean oven',
          createRoom: true,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects adding a task to a room that no longer exists', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {},
      });

      await expectLater(
        service.createCustomCleaningTask(
          'group-1',
          roomName: 'Kitchen',
          taskName: 'Clean oven',
          createRoom: false,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects empty room or task names', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {},
      });

      await expectLater(
        service.createCustomCleaningTask(
          'group-1',
          roomName: '  ',
          taskName: 'Clean oven',
          createRoom: true,
        ),
        throwsA(isA<StateError>()),
      );

      await expectLater(
        service.createCustomCleaningTask(
          'group-1',
          roomName: 'Kitchen',
          taskName: '  ',
          createRoom: true,
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
