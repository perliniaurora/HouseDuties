import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/sync_service.dart';
import 'package:house_duties/models/group_member.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupSyncService(db: firestore);
  });

  group('GroupSyncService - watchMembers', () {
    test('returns registered members with their profile data', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['user-1', 'user-2'],
        'memberNames': {'user-1': 'Aurora', 'user-2': 'Bianca'},
        'memberAvatars': {
          'user-1': 'avatar:ochre:sun',
          'user-2': 'avatar:plum:pet',
        },
      });

      final members = await service.watchMembers('group-1').first;

      expect(members, hasLength(2));
      expect(members[0].uid, 'user-1');
      expect(members[0].name, 'Aurora');
      expect(members[0].avatarCode, 'avatar:ochre:sun');
      expect(members[0].isRegistered, isTrue);

      expect(members[1].uid, 'user-2');
      expect(members[1].name, 'Bianca');
      expect(members[1].avatarCode, 'avatar:plum:pet');
      expect(members[1].isRegistered, isTrue);
    });

    test('includes legacy roommates without registered accounts', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['user-1'],
        'memberNames': {'user-1': 'Aurora'},
        'roommates': ['Aurora', 'Bianca'],
      });

      final members = await service.watchMembers('group-1').first;

      expect(members, hasLength(2));
      expect(members[1].uid, 'legacy_Bianca');
      expect(members[1].name, 'Bianca');
      expect(members[1].isRegistered, isFalse);
    });

    test('uses UID as fallback name when member name is missing', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['user-1'],
      });

      final members = await service.watchMembers('group-1').first;

      expect(members, hasLength(1));
      expect(members.single.uid, 'user-1');
      expect(members.single.name, 'user-1');
      expect(members.single.isRegistered, isTrue);
      expect(members.single.avatarCode, isNull);
    });

    test('returns an empty list when the group does not exist', () async {
      final members = await service.watchMembers('missing-group').first;

      expect(members, isEmpty);
    });

    test('emits updated members when the group changes', () async {
      final doc = firestore.collection('groups').doc('group-1');

      await doc.set({
        'memberUids': ['user-1'],
        'memberNames': {'user-1': 'Aurora'},
      });

      final updatedEmission = Completer<List<GroupMember>>();
      var emissionCount = 0;

      final subscription = service.watchMembers('group-1').listen((members) {
        emissionCount++;

        if (emissionCount == 2 && !updatedEmission.isCompleted) {
          updatedEmission.complete(members);
        }
      });

      try {
        await Future<void>.delayed(Duration.zero);

        await doc.update({
          'memberNames': {'user-1': 'Alessia'},
        });

        final updatedMembers = await updatedEmission.future.timeout(
          const Duration(seconds: 2),
        );

        expect(updatedMembers.single.name, 'Alessia');
      } finally {
        await subscription.cancel();
      }
    });
  });
}
