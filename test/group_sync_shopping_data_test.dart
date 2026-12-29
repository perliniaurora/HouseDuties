
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupSyncService(db: firestore);
  });

  group('GroupSyncService - shopping data stream', () {
    test('watchShoppingData returns purchases and repayments', () async {
      const aurora = GroupMember(uid: 'a', name: 'Aurora');
      const bianca = GroupMember(uid: 'b', name: 'Bianca');

      final purchase = ShoppingPurchase(
        totalCents: 2000,
        paidBy: aurora,
        splitBetween: [aurora, bianca],
        purchasedAt: DateTime.utc(2026, 12, 20),
      );

      await firestore.collection('groups').doc('group-1').set({
        'shoppingList': [
          {
            'id': 'item-1',
            'name': 'Spesa',
            'quantity': 1,
            'isBought': true,
            'purchase': purchase.toJson(),
          },
        ],
        'shoppingRepayments': [
          {
            'id': 'repayment-1',
            'from': bianca.toJson(),
            'to': aurora.toJson(),
            'amountCents': 500,
            'recordedAt': DateTime.utc(2026, 12, 21).toIso8601String(),
            'recordedByUid': 'b',
          },
        ],
      });

      final data = await service.watchShoppingData('group-1').first;

      expect(data.items, hasLength(1));
      expect(data.items.single.name, 'Spesa');
      expect(data.items.single.purchase?.totalCents, 2000);

      expect(data.repayments, hasLength(1));
      expect(data.repayments.single.amountCents, 500);
      expect(data.repayments.single.fromMember.uid, 'b');
      expect(data.repayments.single.toMember.uid, 'a');
    });

    test('watchShoppingData returns empty lists when no data exists', () async {
      await firestore.collection('groups').doc('group-1').set({
        'shoppingList': [],
      });

      final data = await service.watchShoppingData('group-1').first;

      expect(data.items, isEmpty);
      expect(data.repayments, isEmpty);
    });

    test('watchShoppingData emits updates when Firestore changes', () async {
      final group = firestore.collection('groups').doc('group-1');

      await group.set({'shoppingList': [], 'shoppingRepayments': []});

      final emissions = <int>[];
      final subscription = service
          .watchShoppingData('group-1')
          .listen((data) => emissions.add(data.items.length));

      try {
        await Future<void>.delayed(Duration.zero);

        await group.update({
          'shoppingList': [
            {'id': 'item-1', 'name': 'Pane', 'quantity': 1, 'isBought': false},
          ],
        });

        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(emissions, [0, 1]);
      } finally {
        await subscription.cancel();
      }
    });

    test('watchShoppingData throws when group does not exist', () async {
      expect(
        service.watchShoppingData('missing'),
        emitsError(isA<StateError>()),
      );
    });

    test('watchShoppingData rejects malformed purchase data', () async {
      await firestore.collection('groups').doc('group-1').set({
        'shoppingList': [
          {
            'id': 'item-1',
            'name': 'Spesa',
            'quantity': 1,
            'isBought': true,
            'purchase': {'invalid': true},
          },
        ],
        'shoppingRepayments': [],
      });

      expect(
        service.watchShoppingData('group-1'),
        emitsError(isA<StateError>()),
      );
    });
  });
}
