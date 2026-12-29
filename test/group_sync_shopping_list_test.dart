import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupSyncService(db: firestore);
  });

  const originalItem = ShoppingItem(
    id: 'item-1',
    name: 'Milk',
    quantity: 1,
    addedByUid: 'user-1',
    addedByName: 'Alessia',
  );

  Future<void> createGroup({
    List<Map<String, dynamic>>? items,
    List<String> members = const ['user-1', 'user-2'],
  }) async {
    await firestore.collection('groups').doc('group-1').set({
      'memberUids': members,
      'shoppingList': items ?? [originalItem.toJson()],
    });
  }

  Future<List<dynamic>> readItems() async {
    final snapshot = await firestore.collection('groups').doc('group-1').get();
    return snapshot.data()!['shoppingList'] as List;
  }

  group('updateShoppingList', () {
    test('adds a product and generates an ID', () async {
      await createGroup();

      final added = const ShoppingItem(name: 'Bread', quantity: 2);

      await service.updateShoppingList(
        'group-1',
        [originalItem, added],
        expectedItems: [originalItem],
      );

      final items = await readItems();

      expect(items, hasLength(2));
      expect(items[1]['name'], 'Bread');
      expect(items[1]['quantity'], 2);
      expect(items[1]['id'], isA<String>());
      expect(items[1]['id'], isNotEmpty);
    });

    test('updates the quantity of an existing product', () async {
      await createGroup();

      final updated = originalItem.copyWith(quantity: 3);

      await service.updateShoppingList(
        'group-1',
        [updated],
        expectedItems: [originalItem],
      );

      final items = await readItems();

      expect(items.single['quantity'], 3);
      expect(items.single['id'], 'item-1');
      expect(items.single['name'], 'Milk');
    });

    test('deletes an unpurchased product', () async {
      await createGroup();

      await service.updateShoppingList(
        'group-1',
        [],
        expectedItems: [originalItem],
      );

      expect(await readItems(), isEmpty);
    });

    test('does nothing when proposed list is unchanged', () async {
      await createGroup();

      await service.updateShoppingList(
        'group-1',
        [originalItem],
        expectedItems: [originalItem],
      );

      expect(await readItems(), hasLength(1));
      expect((await readItems()).single['name'], 'Milk');
    });

    test('rejects changes based on an outdated list', () async {
      await createGroup(items: [originalItem.copyWith(quantity: 2).toJson()]);

      await expectLater(
        service.updateShoppingList(
          'group-1',
          [originalItem.copyWith(quantity: 3)],
          expectedItems: [originalItem],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects deleting a purchased product', () async {
      await createGroup(
        items: [
          {
            ...originalItem.toJson(),
            'isBought': true,
            'purchase': {
              'totalCents': 500,
              'paidBy': {'uid': 'user-1', 'name': 'Alessia'},
              'splitBetween': [
                {'uid': 'user-1', 'name': 'Alessia'},
              ],
              'purchasedAt': DateTime.now().toIso8601String(),
            },
          },
        ],
      );

      final purchased = ShoppingItem.fromJson(
        (await readItems()).single as Map<String, dynamic>,
      );

      await expectLater(
        service.updateShoppingList('group-1', [], expectedItems: [purchased]),
        throwsA(isA<StateError>()),
      );
    });

    test('preserves unknown fields of unchanged products', () async {
      const secondItem = ShoppingItem(id: 'item-2', name: 'Bread', quantity: 1);

      await createGroup(
        items: [
          originalItem.toJson(),
          {...secondItem.toJson(), 'legacyField': 'preserve-me'},
        ],
      );

      await service.updateShoppingList(
        'group-1',
        [originalItem.copyWith(quantity: 4), secondItem],
        expectedItems: [originalItem, secondItem],
      );

      final items = await readItems();
      final updatedItem = items[0] as Map;
      final unchangedItem = items[1] as Map;

      expect(updatedItem['quantity'], 4);
      expect(unchangedItem['legacyField'], 'preserve-me');
    });
    test('rejects adding a product with an existing ID', () async {
      await createGroup();

      final duplicate = originalItem.copyWith(name: 'Different product');

      await expectLater(
        service.updateShoppingList(
          'group-1',
          [originalItem, duplicate],
          expectedItems: [originalItem],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('throws when the group does not exist', () async {
      await expectLater(
        service.updateShoppingList('missing-group', [
          const ShoppingItem(name: 'Bread'),
        ], expectedItems: []),
        throwsA(isA<StateError>()),
      );
    });
  });
}
