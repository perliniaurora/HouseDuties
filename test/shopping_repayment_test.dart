import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/models/shopping_repayment.dart';
import 'package:house_duties/utils/shopping_balance_calculator.dart';

void main() {
  const aurora = GroupMember(uid: 'a', name: 'Aurora');
  const bianca = GroupMember(uid: 'b', name: 'Bianca');

  final item = ShoppingItem(
    name: 'Detergent',
    isBought: true,
    purchase: ShoppingPurchase(
      totalCents: 2000,
      paidBy: aurora,
      splitBetween: [aurora, bianca],
      purchasedAt: DateTime.utc(2026, 12, 17),
    ),
  );

  ShoppingRepayment repayment(int cents) {
    return ShoppingRepayment(
      id: 'repayment-1',
      fromMember: bianca,
      toMember: aurora,
      amountCents: cents,
      recordedAt: DateTime.utc(2026, 12, 17),
      recordedByUid: bianca.uid,
    );
  }

  test('Full repayment clears both balances', () {
    final balances = ShoppingBalanceCalculator.calculate(
      [item],
      repayments: [repayment(1000)],
    );

    expect(balances, {'a': 0, 'b': 0});
  });

  test('Partial repayment reduces the outstanding debt', () {
    final balances = ShoppingBalanceCalculator.calculate(
      [item],
      repayments: [repayment(400)],
    );

    expect(balances, {'a': 600, 'b': -600});
  });

  test('Repayment survives JSON serialization', () {
    final original = repayment(1000);
    final restored = ShoppingRepayment.fromJson(original.toJson());

    expect(restored.toJson(), original.toJson());
  });

  test('Duplicate repayment IDs are not counted twice', () {
    final payment = repayment(400);

    expect(
      ShoppingBalanceCalculator.calculate(
        [item],
        repayments: [payment, payment],
      ),
      {'a': 600, 'b': -600},
    );
  });

  test('Suggests correct repayment after a partial payment', () {
    final balances = ShoppingBalanceCalculator.calculate(
      [item],
      repayments: [repayment(400)],
    );

    expect(ShoppingBalanceCalculator.suggestedTransfers(balances), [
      (fromUid: 'b', toUid: 'a', cents: 600),
    ]);
  });

  test('Rejects negative and zero repayments', () {
    expect(() => repayment(0), throwsArgumentError);
    expect(() => repayment(-100), throwsArgumentError);
  });
}
