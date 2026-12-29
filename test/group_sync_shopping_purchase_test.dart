import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;
  late GroupSyncService service;

  const aurora = GroupMember(uid: 'user-1', name: 'Aurora');
  const bianca = GroupMember(uid: 'user-2', name: 'Bianca');

  const originalItem = ShoppingItem(
    id: 'item-1',
    name: 'Milk',
    quantity: 1,
    addedByUid: 'user-1',
    addedByName: 'Aurora',
  );

  setUp(() {
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(mockUser: MockUser(uid: 'user-1'), signedIn: true);
    service = GroupSyncService(db: firestore, auth: auth);
  });

  ShoppingPurchase createPurchase({
    GroupMember? paidBy,
    List<GroupMember>? splitBetween,
  }) {
    return ShoppingPurchase(
      totalCents: 1500,
      paidBy: paidBy ?? aurora,
      splitBetween: splitBetween ?? [aurora, bianca],
      purchasedAt: DateTime.utc(2026, 12, 20),
    );
  }

  Future<void> createGroup({
    List<String> members = const ['user-1', 'user-2'],
  }) async {
    await firestore.collection('groups').doc('group-1').set({
      'memberUids': members,
      'memberNames': {'user-1': 'Aurora', 'user-2': 'Bianca'},
      'shoppingList': [originalItem.toJson()],
      'shoppingRepayments': [],
    });
  }

  group('updateShoppingList - purchase registration', () {
    test('registers a purchase and records house activity', () async {
      await createGroup();

      final purchase = createPurchase();
      final purchasedItem = originalItem.copyWith(
        isBought: true,
        purchase: purchase,
      );

      await service.updateShoppingList(
        'group-1',
        [purchasedItem],
        expectedItems: [originalItem],
        newPurchase: purchase,
      );

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();
      final data = document.data()!;

      final items = data['shoppingList'] as List;
      final savedItem = Map<String, dynamic>.from(items.single as Map);
      final savedPurchase = Map<String, dynamic>.from(
        savedItem['purchase'] as Map,
      );

      expect(savedItem['isBought'], isTrue);
      expect(savedPurchase['totalCents'], 1500);
      expect(savedPurchase['paidBy']['uid'], 'user-1');
      expect(savedPurchase['splitBetween'], hasLength(2));

      final activity = await firestore
          .collection('groups')
          .doc('group-1')
          .collection('houseActivity')
          .get();

      expect(activity.docs, hasLength(1));

      final activityData = activity.docs.single.data();
      expect(activityData['actorUid'], 'user-1');
      expect(activityData['actorName'], 'Aurora');
      expect(activityData['type'], 'purchaseRegistered');
      expect(activityData['detail'], 'Milk');
    });

    test('rejects a purchase involving a non-member', () async {
      await createGroup(members: ['user-1']);

      final purchase = createPurchase();
      final purchasedItem = originalItem.copyWith(
        isBought: true,
        purchase: purchase,
      );

      await expectLater(
        service.updateShoppingList(
          'group-1',
          [purchasedItem],
          expectedItems: [originalItem],
          newPurchase: purchase,
        ),
        throwsA(isA<StateError>()),
      );

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();
      final savedItem =
          (document.data()!['shoppingList'] as List).single as Map;

      expect(savedItem['isBought'], isFalse);
      expect(savedItem['purchase'], isNull);
    });

    test(
      'rejects a purchase not associated with an existing product',
      () async {
        await createGroup();

        final purchase = createPurchase();
        final newItem = const ShoppingItem(
          id: 'new-item',
          name: 'Bread',
          quantity: 1,
        ).copyWith(isBought: true, purchase: purchase);

        await expectLater(
          service.updateShoppingList(
            'group-1',
            [originalItem, newItem],
            expectedItems: [originalItem],
            newPurchase: purchase,
          ),
          throwsA(isA<StateError>()),
        );

        final document = await firestore
            .collection('groups')
            .doc('group-1')
            .get();

        expect((document.data()!['shoppingList'] as List), hasLength(1));
      },
    );
  });
}
