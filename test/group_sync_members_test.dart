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

  group('GroupSyncService - member management', () {
    test('joinGroupById adds a member and trims the display name', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['user-1'],
        'memberNames': {'user-1': 'Alessia'},
        'roommates': ['Alessia'],
      });

      final result = await service.joinGroupById(
        groupId: ' group-1 ',
        uid: 'user-2',
        displayName: '  Bianca  ',
      );

      expect(result, isTrue);

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['memberUids'], containsAll(['user-1', 'user-2']));
      expect(data['memberNames']['user-2'], 'Bianca');
      expect(data['roommates'], containsAll(['Alessia', 'Bianca']));
    });

    test('joinGroupById does not duplicate existing members', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['user-1', 'user-2'],
        'memberNames': {'user-2': 'Bianca'},
        'roommates': ['Bianca'],
      });

      final result = await service.joinGroupById(
        groupId: 'group-1',
        uid: 'user-2',
        displayName: 'Bianca',
      );

      expect(result, isTrue);

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['memberUids'], ['user-1', 'user-2']);
      expect(data['roommates'], ['Bianca']);
    });

    test('joinGroupById uses UID when display name is missing', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': [],
        'memberNames': <String, String>{},
        'roommates': [],
      });

      final result = await service.joinGroupById(
        groupId: 'group-1',
        uid: 'user-2',
      );

      expect(result, isTrue);

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['memberNames']['user-2'], 'user-2');
      expect(data['roommates'], isEmpty);
    });

    test('joinGroupById rejects empty or invalid IDs', () async {
      expect(
        await service.joinGroupById(groupId: '  ', uid: 'user-1'),
        isFalse,
      );

      expect(
        await service.joinGroupById(groupId: 'invalid/id', uid: 'user-1'),
        isFalse,
      );
    });

    test('joinGroupById returns false when group does not exist', () async {
      final result = await service.joinGroupById(
        groupId: 'missing-group',
        uid: 'user-1',
      );

      expect(result, isFalse);
    });

    test('upsertMember adds UID when includeInMemberUids is true', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['user-1'],
        'memberNames': {'user-1': 'Alessia'},
        'roommates': ['Alessia'],
      });

      await service.upsertMember(
        groupId: 'group-1',
        uid: 'user-2',
        displayName: '  Bianca  ',
        includeInMemberUids: true,
      );

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['memberUids'], containsAll(['user-1', 'user-2']));
      expect(data['memberNames']['user-2'], 'Bianca');
      expect(data['roommates'], containsAll(['Alessia', 'Bianca']));
    });

    test(
      'upsertMember does not add UID when includeInMemberUids is false',
      () async {
        await firestore.collection('groups').doc('group-1').set({
          'memberUids': ['user-1'],
          'memberNames': {'user-1': 'Alessia'},
          'roommates': ['Alessia'],
        });

        await service.upsertMember(
          groupId: 'group-1',
          uid: 'user-2',
          displayName: 'Bianca',
          includeInMemberUids: false,
        );

        final data = (await firestore.collection('groups').doc('group-1').get())
            .data()!;

        expect(data['memberUids'], ['user-1']);
        expect(data['memberNames']['user-2'], 'Bianca');
        expect(data['roommates'], contains('Bianca'));
      },
    );

    test('upsertMember ignores empty required values', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['user-1'],
        'memberNames': {'user-1': 'Alessia'},
        'roommates': ['Alessia'],
      });

      await service.upsertMember(
        groupId: 'group-1',
        uid: 'user-2',
        displayName: '  ',
        includeInMemberUids: true,
      );

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['memberUids'], ['user-1']);
      expect(data['memberNames'], {'user-1': 'Alessia'});
      expect(data['roommates'], ['Alessia']);
    });
  });
}
