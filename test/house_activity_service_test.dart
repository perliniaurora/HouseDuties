import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:house_duties/models/house_activity.dart';
import 'package:house_duties/services/house_activity_service.dart';

void main() {
  group('HouseActivityService.record', () {
    test('records the authenticated member and trims the detail', () async {
      final firestore = FakeFirebaseFirestore();
      final group = firestore.collection('groups').doc('group-1');
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'user-1'),
        signedIn: true,
      );

      await firestore.runTransaction((transaction) async {
        HouseActivityService.record(
          transaction,
          group,
          {
            'memberNames': {'user-1': 'Alessia'},
          },
          HouseActivityType.cleaningCompleted,
          '  Kitchen cleaned  ',
          auth: auth,
        );
      });

      final snapshot = await group.collection('houseActivity').get();

      expect(snapshot.docs, hasLength(1));

      final data = snapshot.docs.single.data();
      expect(data['actorUid'], 'user-1');
      expect(data['actorName'], 'Alessia');
      expect(data['type'], 'cleaningCompleted');
      expect(data['detail'], 'Kitchen cleaned');
      expect(data['createdAt'], isNotNull);
    });

    test('uses an empty actor name when the member name is missing', () async {
      final firestore = FakeFirebaseFirestore();
      final group = firestore.collection('groups').doc('group-1');
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'user-1'),
        signedIn: true,
      );

      await firestore.runTransaction((transaction) async {
        HouseActivityService.record(
          transaction,
          group,
          {'memberNames': {}},
          HouseActivityType.purchaseRegistered,
          'Purchased groceries',
          auth: auth,
        );
      });

      final snapshot = await group.collection('houseActivity').get();

      expect(snapshot.docs.single.data()['actorName'], '');
    });

    test('rejects recording when nobody is authenticated', () async {
      final firestore = FakeFirebaseFirestore();
      final group = firestore.collection('groups').doc('group-1');
      final auth = MockFirebaseAuth(signedIn: false);

      await expectLater(
        firestore.runTransaction((transaction) async {
          HouseActivityService.record(
            transaction,
            group,
            {},
            HouseActivityType.absenceAdded,
            'Absence',
            auth: auth,
          );
        }),
        throwsA(isA<StateError>()),
      );
    });

    test('truncates long details to 300 characters', () async {
      final firestore = FakeFirebaseFirestore();
      final group = firestore.collection('groups').doc('group-1');
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'user-1'),
        signedIn: true,
      );

      final detail = 'a' * 350;

      await firestore.runTransaction((transaction) async {
        HouseActivityService.record(
          transaction,
          group,
          {},
          HouseActivityType.repaymentRecorded,
          detail,
          auth: auth,
        );
      });

      final snapshot = await group.collection('houseActivity').get();

      expect(snapshot.docs.single.data()['detail'], hasLength(300));
    });
  });

  group('HouseActivityService.watch', () {
    test('returns valid activities ordered from newest to oldest', () async {
      final firestore = FakeFirebaseFirestore();
      final group = firestore.collection('groups').doc('group-1');
      final activities = group.collection('houseActivity');

      await activities.doc('old').set({
        'actorUid': 'user-1',
        'actorName': 'Anna',
        'type': 'cleaningCompleted',
        'detail': 'Bathroom',
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 20)),
      });

      await activities.doc('new').set({
        'actorUid': 'user-2',
        'actorName': 'Luca',
        'type': 'purchaseRegistered',
        'detail': 'Groceries',
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 22)),
      });

      final result = await HouseActivityService.watch(group).first;

      expect(result, hasLength(2));
      expect(result.first.actorName, 'Luca');
      expect(result.first.detail, 'Groceries');
      expect(result.last.actorName, 'Anna');
    });

    test('ignores invalid activity records', () async {
      final firestore = FakeFirebaseFirestore();
      final group = firestore.collection('groups').doc('group-1');
      final activities = group.collection('houseActivity');

      await activities.doc('valid').set({
        'actorUid': 'user-1',
        'actorName': 'Anna',
        'type': 'absenceAdded',
        'detail': '2026-12-22',
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 22)),
      });

      await activities.doc('invalid').set({
        'actorUid': '',
        'actorName': 'Unknown',
        'type': 'invalidType',
        'detail': 'Invalid record',
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 23)),
      });

      final result = await HouseActivityService.watch(group).first;

      expect(result, hasLength(1));
      expect(result.single.actorName, 'Anna');
    });

    test('limits the activity history to 20 records', () async {
      final firestore = FakeFirebaseFirestore();
      final group = firestore.collection('groups').doc('group-1');
      final activities = group.collection('houseActivity');

      for (var i = 0; i < 25; i++) {
        await activities.doc('activity-$i').set({
          'actorUid': 'user-1',
          'actorName': 'Member',
          'type': 'cleaningCompleted',
          'detail': 'Task $i',
          'createdAt': Timestamp.fromDate(
            DateTime.utc(2026, 12, 1).add(Duration(minutes: i)),
          ),
        });
      }

      final result = await HouseActivityService.watch(group).first;

      expect(result, hasLength(20));
      expect(result.first.detail, 'Task 24');
      expect(result.last.detail, 'Task 5');
    });
  });
}
