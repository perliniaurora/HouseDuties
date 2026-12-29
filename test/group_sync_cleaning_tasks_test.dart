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

  group('GroupSyncService - watchCleaningTasks', () {
    test('returns cleaning tasks grouped by room', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {
          'Kitchen': [
            {'name': 'Wash dishes', 'isCompleted': false},
            {'name': 'Clean counter', 'isCompleted': true},
          ],
          'Bathroom': [
            {'name': 'Clean shower', 'isCompleted': false},
          ],
        },
      });

      final rooms = await service.watchCleaningTasks('group-1').first;

      expect(rooms.keys, containsAll(['Kitchen', 'Bathroom']));
      expect(rooms['Kitchen'], hasLength(2));
      expect(rooms['Kitchen']![0].name, 'Wash dishes');
      expect(rooms['Kitchen']![0].isCompleted, isFalse);
      expect(rooms['Kitchen']![1].isCompleted, isTrue);
      expect(rooms['Bathroom']!.single.name, 'Clean shower');
    });

    test(
      'returns an empty room map when there are no cleaning tasks',
      () async {
        await firestore.collection('groups').doc('group-1').set({
          'cleaningTasks': {},
        });

        final rooms = await service.watchCleaningTasks('group-1').first;

        expect(rooms, isEmpty);
      },
    );

    test('throws when the group does not exist', () async {
      await expectLater(
        service.watchCleaningTasks('missing-group'),
        emitsError(isA<StateError>()),
      );
    });

    test('throws when cleaning task data is invalid', () async {
      await firestore.collection('groups').doc('group-1').set({
        'cleaningTasks': {
          'Kitchen': [
            {'invalid': 'task'},
          ],
        },
      });

      await expectLater(
        service.watchCleaningTasks('group-1'),
        emitsError(isA<StateError>()),
      );
    });
  });
}
