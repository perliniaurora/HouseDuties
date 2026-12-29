import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;
  late GroupSyncService service;

  final aurora = const GroupMember(uid: 'a', name: 'Aurora');
  final bianca = const GroupMember(uid: 'b', name: 'Bianca');

  setUp(() {
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'b', email: 'bianca@example.com'),
      signedIn: true,
    );
    service = GroupSyncService(db: firestore, auth: auth);
  });

  Future<void> createGroup({List<String> memberUids = const ['a', 'b']}) async {
    final purchase = ShoppingPurchase(
      totalCents: 2000,
      paidBy: aurora,
      splitBetween: [aurora, bianca],
      purchasedAt: DateTime.utc(2026, 12, 20),
    );

    await firestore.collection('groups').doc('group-1').set({
      'memberUids': memberUids,
      'memberNames': {'a': 'Aurora', 'b': 'Bianca'},
      'shoppingList': [
        {
          'id': 'item-1',
          'name': 'Spesa',
          'quantity': 1,
          'isBought': true,
          'purchase': purchase.toJson(),
        },
      ],
      'shoppingRepayments': [],
    });
  }

  group('GroupSyncService - shopping repayments', () {
    test(
      'registerShoppingRepayment saves repayment and house activity',
      () async {
        await createGroup();

        await service.registerShoppingRepayment(
          groupId: 'group-1',
          fromMember: bianca,
          toMember: aurora,
          amountCents: 1000,
          recordedByUid: 'b',
        );

        final document = await firestore
            .collection('groups')
            .doc('group-1')
            .get();
        final data = document.data()!;

        final repayments = data['shoppingRepayments'] as List;
        expect(repayments, hasLength(1));

        final repayment = Map<String, dynamic>.from(repayments.first as Map);
        expect(repayment['amountCents'], 1000);
        expect(repayment['from']['uid'], 'b');
        expect(repayment['to']['uid'], 'a');
        expect(repayment['recordedByUid'], 'b');

        final activity = await firestore
            .collection('groups')
            .doc('group-1')
            .collection('houseActivity')
            .get();

        expect(activity.docs, hasLength(1));

        final activityData = activity.docs.single.data();
        expect(activityData['actorUid'], 'b');
        expect(activityData['actorName'], 'Bianca');
        expect(activityData['type'], 'repaymentRecorded');
        expect(activityData['detail'], 'Bianca → Aurora');
      },
    );

    test(
      'registerShoppingRepayment rejects an amount greater than debt',
      () async {
        await createGroup();

        expect(
          () => service.registerShoppingRepayment(
            groupId: 'group-1',
            fromMember: bianca,
            toMember: aurora,
            amountCents: 1001,
            recordedByUid: 'b',
          ),
          throwsA(isA<StateError>()),
        );

        final document = await firestore
            .collection('groups')
            .doc('group-1')
            .get();

        expect(document.data()!['shoppingRepayments'], isEmpty);
      },
    );

    test(
      'registerShoppingRepayment rejects a user no longer in the group',
      () async {
        await createGroup(memberUids: ['a']);

        expect(
          () => service.registerShoppingRepayment(
            groupId: 'group-1',
            fromMember: bianca,
            toMember: aurora,
            amountCents: 1000,
            recordedByUid: 'b',
          ),
          throwsA(isA<StateError>()),
        );

        final document = await firestore
            .collection('groups')
            .doc('group-1')
            .get();

        expect(document.data()!['shoppingRepayments'], isEmpty);
      },
    );

    test('registerShoppingRepayment rejects a missing group', () async {
      expect(
        () => service.registerShoppingRepayment(
          groupId: 'missing',
          fromMember: bianca,
          toMember: aurora,
          amountCents: 1000,
          recordedByUid: 'b',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test(
      'registerShoppingRepayment rejects an unauthenticated session',
      () async {
        await createGroup();

        final unauthenticatedAuth = MockFirebaseAuth(signedIn: false);
        final unauthenticatedService = GroupSyncService(
          db: firestore,
          auth: unauthenticatedAuth,
        );

        expect(
          () => unauthenticatedService.registerShoppingRepayment(
            groupId: 'group-1',
            fromMember: bianca,
            toMember: aurora,
            amountCents: 1000,
            recordedByUid: 'b',
          ),
          throwsA(isA<StateError>()),
        );

        final document = await firestore
            .collection('groups')
            .doc('group-1')
            .get();

        expect(document.data()!['shoppingRepayments'], isEmpty);
      },
    );
  });
}
