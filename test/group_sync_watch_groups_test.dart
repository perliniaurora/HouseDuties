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

  group('GroupSyncService - watchGroupsForUser', () {
    test('returns only groups containing the user UID', () async {
      await firestore.collection('groups').doc('group-1').set({
        'name': 'Casa principale',
        'location': 'Jesi',
        'memberUids': ['user-1', 'user-2'],
      });

      await firestore.collection('groups').doc('group-2').set({
        'name': 'Altra casa',
        'location': 'Ancona',
        'memberUids': ['user-2'],
      });

      final groups = await service.watchGroupsForUser('user-1').first;

      expect(groups, hasLength(1));
      expect(groups.single.id, 'group-1');
      expect(groups.single.name, 'Casa principale');
      expect(groups.single.location, 'Jesi');
    });

    test('returns an empty list when the user has no groups', () async {
      await firestore.collection('groups').doc('group-1').set({
        'name': 'Casa principale',
        'location': 'Jesi',
        'memberUids': ['another-user'],
      });

      final groups = await service.watchGroupsForUser('user-1').first;

      expect(groups, isEmpty);
    });

    test('uses empty strings when name and location are missing', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['user-1'],
      });

      final groups = await service.watchGroupsForUser('user-1').first;

      expect(groups, hasLength(1));
      expect(groups.single.name, '');
      expect(groups.single.location, '');
    });
  });
}
