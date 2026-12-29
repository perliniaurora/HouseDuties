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

  Future<void> createGroup(
    String groupId, {
    List<String> memberUids = const ['user-1', 'user-2'],
  }) async {
    await firestore.collection('groups').doc(groupId).set({
      'memberUids': memberUids,
      'memberNames': {for (final uid in memberUids) uid: 'Old $uid'},
      'roommates': [for (final uid in memberUids) 'Old $uid'],
      'memberAvatars': {'user-2': 'avatar:ochre:sun'},
    });
  }

  group('publishMemberProfile', () {
    test('updates name and avatar in every group', () async {
      await createGroup('group-a');
      await createGroup('group-b');

      await service.publishMemberProfile(
        uid: 'user-1',
        name: 'Alessia',
        avatarCode: 'avatar:plum:pet',
        sessionActive: () => true,
      );

      for (final groupId in ['group-a', 'group-b']) {
        final data = (await firestore.collection('groups').doc(groupId).get())
            .data()!;

        expect(data['memberNames']['user-1'], 'Alessia');
        expect(data['memberAvatars']['user-1'], 'avatar:plum:pet');
        expect(data['memberNames']['user-2'], 'Old user-2');
        expect(data['memberAvatars']['user-2'], 'avatar:ochre:sun');
        expect(data['roommates'], contains('Alessia'));
      }
    });

    test('does nothing when the session is inactive initially', () async {
      await createGroup('group-a');

      await service.publishMemberProfile(
        uid: 'user-1',
        name: 'Alessia',
        avatarCode: 'avatar:plum:pet',
        sessionActive: () => false,
      );

      final data = (await firestore.collection('groups').doc('group-a').get())
          .data()!;

      expect(data['memberNames']['user-1'], 'Old user-1');
      expect(data['memberAvatars']['user-1'], isNull);
    });

    test('does not update groups where the user is not a member', () async {
      await createGroup('group-a', memberUids: const ['user-2']);

      await service.publishMemberProfile(
        uid: 'user-1',
        name: 'Alessia',
        avatarCode: 'avatar:plum:pet',
        sessionActive: () => true,
      );

      final data = (await firestore.collection('groups').doc('group-a').get())
          .data()!;

      expect(data['memberNames']['user-2'], 'Old user-2');
      expect(data['memberAvatars']['user-1'], isNull);
    });

    test('does nothing when the user has no groups', () async {
      await service.publishMemberProfile(
        uid: 'user-1',
        name: 'Alessia',
        avatarCode: 'avatar:plum:pet',
        sessionActive: () => true,
      );

      expect((await firestore.collection('groups').get()).docs, isEmpty);
    });

    test('stops updating groups when the session becomes inactive', () async {
      await createGroup('group-a');
      await createGroup('group-b');

      var sessionChecks = 0;

      await service.publishMemberProfile(
        uid: 'user-1',
        name: 'Alessia',
        avatarCode: 'avatar:plum:pet',
        sessionActive: () {
          sessionChecks++;
          return sessionChecks <= 4;
        },
      );

      final first = (await firestore.collection('groups').doc('group-a').get())
          .data()!;

      final second = (await firestore.collection('groups').doc('group-b').get())
          .data()!;

      final updatedGroups = [
        first,
        second,
      ].where((data) => data['memberNames']['user-1'] == 'Alessia');

      expect(updatedGroups.length, 1);
    });
  });
}
