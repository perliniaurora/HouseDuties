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

  Future<void> createGroup({
    String groupId = 'group-1',
    Map<String, dynamic> cleaningTasks = const {'Kitchen': [], 'Bathroom': []},
  }) async {
    await firestore.collection('groups').doc(groupId).set({
      'cleaningTasks': cleaningTasks,
    });
  }

  group('createCleaningRoom', () {
    test('creates a new room without changing existing rooms', () async {
      await createGroup();

      final result = await service.createCleaningRoom('group-1', 'Bedroom');

      expect(result, isTrue);

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(
        data['cleaningTasks'].keys,
        containsAll(['Kitchen', 'Bathroom', 'Bedroom']),
      );
      expect(data['cleaningTasks']['Bedroom'], isEmpty);
      expect(data['cleaningTasks']['Kitchen'], isEmpty);
      expect(data['cleaningTasks']['Bathroom'], isEmpty);
    });

    test('trims whitespace from the room name', () async {
      await createGroup();

      final result = await service.createCleaningRoom('group-1', '  Bedroom  ');

      expect(result, isTrue);

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['cleaningTasks'].containsKey('Bedroom'), isTrue);
    });

    test('rejects duplicate room names ignoring case', () async {
      await createGroup();

      final result = await service.createCleaningRoom('group-1', 'kItChEn');

      expect(result, isFalse);
    });

    test('rejects an empty room name', () async {
      await createGroup();

      final result = await service.createCleaningRoom('group-1', '   ');

      expect(result, isFalse);
    });

    test('rejects an empty group ID', () async {
      final result = await service.createCleaningRoom('', 'Bedroom');

      expect(result, isFalse);
    });

    test('returns true when the group has no cleaning tasks', () async {
      await createGroup(cleaningTasks: {});

      final result = await service.createCleaningRoom('group-1', 'Bedroom');

      expect(result, isTrue);

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['cleaningTasks'], {'Bedroom': []});
    });
  });
}
