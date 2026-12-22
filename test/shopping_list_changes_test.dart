import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/utils/shopping_list_changes.dart';

void main() {
  const soap = ShoppingItem(id: '1', name: 'Soap');
  const milk = ShoppingItem(id: '2', name: 'Milk');
  const bread = ShoppingItem(id: '3', name: 'Bread');

  ShoppingListChange apply(
    List<ShoppingItem> current,
    List<ShoppingItem> expected,
    List<ShoppingItem> proposed,
  ) => ShoppingListChanges.apply(
    current: current,
    expected: expected,
    proposed: proposed,
  );

  test('Concurrent additions preserve both products', () {
    expect(apply([soap, bread], [soap], [soap, milk]).items, [
      soap,
      bread,
      milk,
    ]);
  });

  test('Add does not resurrect a product that has been deleted', () {
    expect(apply([], [soap], [soap, milk]).items, [milk]);
  });

  test('An edit targets a stable ID after another product is deleted', () {
    final updated = milk.copyWith(quantity: 3);
    expect(apply([milk, bread], [soap, milk], [soap, updated]).items, [
      updated,
      bread,
    ]);
  });

  test('Stale edit or delete of the same product is rejected', () {
    final changed = soap.copyWith(quantity: 2);
    expect(() => apply([changed], [soap], []), throwsStateError);
    expect(
      () => apply([changed], [soap], [soap.copyWith(name: 'Foam')]),
      throwsStateError,
    );
  });

  test('Legacy products require an unchanged list for edits', () {
    const old = ShoppingItem(name: 'Old');
    expect(() => apply([bread, old], [old], []), throwsStateError);
    expect(apply([old], [old], []).items, isEmpty);
  });

  test('Duplicate IDs cannot be edited or inserted', () {
    expect(() => apply([soap, soap], [soap], []), throwsStateError);
    expect(() => apply([soap], [], [soap]), throwsStateError);
  });

  test('No-op keeps the latest list untouched', () {
    final result = apply([soap, milk], [soap], [soap]);
    expect(result.changed, isFalse);
    expect(result.items, [soap, milk]);
  });

  test(
    'Purchase is registered on the correct product and cannot be deleted',
    () {
      const a = GroupMember(uid: 'a', name: 'Aurora');
      const b = GroupMember(uid: 'b', name: 'Bianca');
      final purchase = ShoppingPurchase(
        totalCents: 1000,
        paidBy: a,
        splitBetween: [a, b],
        purchasedAt: DateTime.utc(2026, 12, 22),
      );
      final bought = milk.copyWith(purchase: purchase);
      final result = apply([milk, bread], [soap, milk], [soap, bought]);
      expect(result.previous, milk);
      expect(result.replacement, bought);
      expect(result.items.first.purchase!.totalCents, 1000);
      expect(result.items.last, bread);
      expect(() => apply([bought], [bought], []), throwsStateError);
      expect(
        apply([bought], [bought], [
          bought.copyWith(isBought: false),
        ]).items.first.purchase,
        isNull,
      );
    },
  );
}
