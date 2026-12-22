import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_group_data.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/models/shopping_repayment.dart';
import 'package:house_duties/utils/shopping_balance_calculator.dart';

void main() {
  test('One group snapshot contains both financial inputs', () {
    const a = GroupMember(uid: 'a', name: 'Aurora');
    const b = GroupMember(uid: 'b', name: 'Bianca');
    final date = DateTime.utc(2026, 12, 22);
    final item = ShoppingItem(
      id: '1',
      name: 'Soap',
      isBought: true,
      purchase: ShoppingPurchase(
        totalCents: 1000,
        paidBy: a,
        splitBetween: [a, b],
        purchasedAt: date,
      ),
    );
    final repayment = ShoppingRepayment(
      id: 'r1',
      fromMember: b,
      toMember: a,
      amountCents: 500,
      recordedAt: date,
      recordedByUid: 'b',
    );
    final previous = ShoppingGroupData.fromGroup({
      'shoppingList': [item.toJson()],
    });
    final next = ShoppingGroupData.fromGroup({
      'shoppingList': [item.toJson()],
      'shoppingRepayments': [repayment.toJson()],
    });
    expect(
      ShoppingBalanceCalculator.calculate(
        previous.items,
        repayments: previous.repayments,
      ),
      {'a': 500, 'b': -500},
    );
    expect(
      ShoppingBalanceCalculator.calculate(
        next.items,
        repayments: next.repayments,
      ),
      {'a': 0, 'b': 0},
    );
    expect(() => next.items.clear(), throwsUnsupportedError);
    expect(() => next.repayments.clear(), throwsUnsupportedError);
  });

  test('Malformed purchase is not silently discarded', () {
    expect(
      () => ShoppingGroupData.fromGroup({
        'shoppingList': [
          {
            'name': 'Soap',
            'purchase': {'totalCents': 1000},
          },
        ],
      }),
      throwsStateError,
    );
  });

  test('Missing shopping data does not become an empty list', () {
    expect(() => ShoppingGroupData.fromGroup({}), throwsStateError);
  });
}
