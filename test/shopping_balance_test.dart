import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/utils/shopping_balance_calculator.dart';

void main() {
  const aurora = GroupMember(uid: 'a', name: 'Aurora');
  const bianca = GroupMember(uid: 'b', name: 'Bianca');
  const alessia = GroupMember(uid: 'c', name: 'Alessia');

  ShoppingPurchase purchase({
    required int cents,
    required GroupMember payer,
    required List<GroupMember> participants,
  }) {
    return ShoppingPurchase(
      totalCents: cents,
      paidBy: payer,
      splitBetween: participants,
      purchasedAt: DateTime.utc(2026, 12, 17),
    );
  }

  test('Splits a purchase between three roommates', () {
    final item = ShoppingItem(
      name: 'Cleaning products',
      isBought: true,
      purchase: purchase(
        cents: 3000,
        payer: aurora,
        participants: [aurora, bianca, alessia],
      ),
    );

    expect(ShoppingBalanceCalculator.calculate([item]), {
      'a': 2000,
      'b': -1000,
      'c': -1000,
    });
  });

  test('Handles rounding without losing cents', () {
    final receipt = purchase(
      cents: 1000,
      payer: aurora,
      participants: [alessia, bianca, aurora],
    );

    final shares = ShoppingBalanceCalculator.shares(receipt);

    expect(shares, {'a': 334, 'b': 333, 'c': 333});
    expect(shares.values.reduce((a, b) => a + b), 1000);
  });

  test('The payer does not have to participate in the split', () {
    final item = ShoppingItem(
      name: 'Sponges',
      isBought: true,
      purchase: purchase(
        cents: 1200,
        payer: aurora,
        participants: [bianca, alessia],
      ),
    );

    expect(ShoppingBalanceCalculator.calculate([item]), {
      'a': 1200,
      'b': -600,
      'c': -600,
    });
  });

  test('Balances combine multiple purchases', () {
    final first = ShoppingItem(
      name: 'Soap',
      isBought: true,
      purchase: purchase(
        cents: 1000,
        payer: aurora,
        participants: [aurora, bianca],
      ),
    );

    final second = ShoppingItem(
      name: 'Detergent',
      isBought: true,
      purchase: purchase(
        cents: 600,
        payer: bianca,
        participants: [aurora, bianca],
      ),
    );

    expect(ShoppingBalanceCalculator.calculate([first, second]), {
      'a': 200,
      'b': -200,
    });
  });

  test('Legacy purchases do not create unknown debts', () {
    final item = ShoppingItem.fromJson({
      'name': 'Soap',
      'quantity': 1,
      'isBought': true,
    });

    expect(item.isBought, isTrue);
    expect(item.purchase, isNull);
    expect(ShoppingBalanceCalculator.calculate([item]), isEmpty);
  });

  test('Purchase details survive JSON serialization', () {
    final item = ShoppingItem(
      id: 'item-1',
      name: 'Detergent',
      quantity: 2,
      isBought: true,
      addedByUid: aurora.uid,
      addedByName: aurora.name,
      purchase: purchase(
        cents: 1500,
        payer: bianca,
        participants: [aurora, bianca],
      ),
    );

    final restored = ShoppingItem.fromJson(item.toJson());

    expect(restored.toJson(), item.toJson());
  });

  test('Rejects an empty split', () {
    expect(
      () => purchase(cents: 1000, payer: aurora, participants: []),
      throwsArgumentError,
    );
  });

  test('Rejects duplicate participants', () {
    expect(
      () =>
          purchase(cents: 1000, payer: aurora, participants: [bianca, bianca]),
      throwsArgumentError,
    );
  });
}
