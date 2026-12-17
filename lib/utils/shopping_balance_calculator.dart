import '../models/shopping_item.dart';
import '../models/shopping_purchase.dart';
import '../models/shopping_repayment.dart';

class ShoppingBalanceCalculator {
  ShoppingBalanceCalculator._();

  static Map<String, int> shares(ShoppingPurchase purchase) {
    final memberIds = purchase.splitBetween.map((member) => member.uid).toList()
      ..sort();

    final baseShare = purchase.totalCents ~/ memberIds.length;
    final remainder = purchase.totalCents % memberIds.length;

    return {
      for (var index = 0; index < memberIds.length; index++)
        memberIds[index]: baseShare + (index < remainder ? 1 : 0),
    };
  }

  static Map<String, int> calculate(
    Iterable<ShoppingItem> items, {
    Iterable<ShoppingRepayment> repayments = const [],
  }) {
    final balances = <String, int>{};

    for (final item in items) {
      final purchase = item.purchase;

      if (!item.isBought || purchase == null) continue;

      balances.update(
        purchase.paidBy.uid,
        (value) => value + purchase.totalCents,
        ifAbsent: () => purchase.totalCents,
      );

      for (final entry in shares(purchase).entries) {
        balances.update(
          entry.key,
          (value) => value - entry.value,
          ifAbsent: () => -entry.value,
        );
      }
    }

    final processedIds = <String>{};

    for (final repayment in repayments) {
      if (!processedIds.add(repayment.id)) continue;

      balances.update(
        repayment.fromMember.uid,
        (value) => value + repayment.amountCents,
        ifAbsent: () => repayment.amountCents,
      );

      balances.update(
        repayment.toMember.uid,
        (value) => value - repayment.amountCents,
        ifAbsent: () => -repayment.amountCents,
      );
    }

    return balances;
  }

  static List<({String fromUid, String toUid, int cents})> suggestedTransfers(
    Map<String, int> balances,
  ) {
    final total = balances.values.fold<int>(0, (sum, value) => sum + value);

    if (total != 0) {
      throw ArgumentError('Balances must sum to zero.');
    }

    final remaining = Map<String, int>.from(balances);

    final debtors = balances.keys.where((uid) => balances[uid]! < 0).toList()
      ..sort();

    final creditors = balances.keys.where((uid) => balances[uid]! > 0).toList()
      ..sort();

    final transfers = <({String fromUid, String toUid, int cents})>[];

    var debtorIndex = 0;
    var creditorIndex = 0;

    while (debtorIndex < debtors.length && creditorIndex < creditors.length) {
      final debtor = debtors[debtorIndex];
      final creditor = creditors[creditorIndex];

      final debt = -remaining[debtor]!;
      final credit = remaining[creditor]!;

      final amount = debt < credit ? debt : credit;

      transfers.add((fromUid: debtor, toUid: creditor, cents: amount));

      remaining[debtor] = remaining[debtor]! + amount;
      remaining[creditor] = remaining[creditor]! - amount;

      if (remaining[debtor] == 0) debtorIndex++;
      if (remaining[creditor] == 0) creditorIndex++;
    }

    return transfers;
  }
}
