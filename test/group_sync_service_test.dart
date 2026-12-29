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

  group('GroupSyncService - group management', () {
    test('createGroup saves the group and its initial data', () async {
      final group = await service.createGroup(
        uid: 'user-1',
        name: '  Casa Mia  ',
        location: '  Parma  ',
        creatorDisplayName: '  Alessia  ',
      );

      expect(group.id, isNotEmpty);
      expect(group.name, 'Casa Mia');
      expect(group.location, 'Parma');

      final document = await firestore
          .collection('groups')
          .doc(group.id)
          .get();

      expect(document.exists, isTrue);

      final data = document.data()!;

      expect(data['name'], 'Casa Mia');
      expect(data['location'], 'Parma');
      expect(data['ownerId'], 'user-1');
      expect(data['memberUids'], ['user-1']);
      expect(data['memberNames'], {'user-1': 'Alessia'});
      expect(data['roommates'], ['Alessia']);
      expect(data['cleaningTasks'], isEmpty);
      expect(data['shoppingList'], isEmpty);
      expect(data['calendarSchedule'], isEmpty);
      expect(data['weeklySchedule'], isA<Map>());
      expect(data['weeklySchedule'], isNotEmpty);
    });

    test('createGroup uses the UID when creator name is empty', () async {
      final group = await service.createGroup(
        uid: 'user-2',
        name: 'Casa',
        location: 'Milano',
        creatorDisplayName: '  ',
      );

      final document = await firestore
          .collection('groups')
          .doc(group.id)
          .get();

      final data = document.data()!;

      expect(data['memberNames'], {'user-2': 'user-2'});
      expect(data['roommates'], isEmpty);
    });

    test('updateGroup trims and saves name and location', () async {
      await firestore.collection('groups').doc('group-1').set({
        'name': 'Old name',
        'location': 'Old location',
      });

      await service.updateGroup(
        groupId: ' group-1 ',
        name: '  New name  ',
        location: '  Torino  ',
      );

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();

      expect(document.data()?['name'], 'New name');
      expect(document.data()?['location'], 'Torino');
    });

    test('updateGroup ignores empty required values', () async {
      await firestore.collection('groups').doc('group-1').set({
        'name': 'Original name',
        'location': 'Original location',
      });

      await service.updateGroup(
        groupId: 'group-1',
        name: '  ',
        location: 'Torino',
      );

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();

      expect(document.data()?['name'], 'Original name');
      expect(document.data()?['location'], 'Original location');
    });

    test('deleteGroup removes the document', () async {
      await firestore.collection('groups').doc('group-1').set({
        'name': 'Casa',
        'location': 'Parma',
      });

      await service.deleteGroup(' group-1 ');

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();

      expect(document.exists, isFalse);
    });

    test('deleteGroup ignores an empty ID', () async {
      await service.deleteGroup('   ');

      expect(
        (await firestore.collection('groups').get()).docs,
        isEmpty,
      );
    });
  });
}
