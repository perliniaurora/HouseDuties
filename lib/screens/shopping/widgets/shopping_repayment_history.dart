import 'package:flutter/material.dart';

import '../../../models/shopping_repayment.dart';
import '../../../utils/shopping_money.dart';

class ShoppingRepaymentHistory extends StatelessWidget {
  final List<ShoppingRepayment> repayments;

  const ShoppingRepaymentHistory({super.key, required this.repayments});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final sorted = List<ShoppingRepayment>.from(repayments)
      ..sort((first, second) => second.recordedAt.compareTo(first.recordedAt));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Repayment history', style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        if (sorted.isEmpty)
          const Text('No repayments recorded.')
        else
          for (final repayment in sorted)
            Card(
              color: theme.cardColor,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: theme.dividerColor),
              ),
              child: ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: Text(
                  '${repayment.fromMember.displayName} repaid '
                  '${repayment.toMember.displayName}',
                ),
                subtitle: Text(
                  MaterialLocalizations.of(context)
                      .formatMediumDate(repayment.recordedAt.toLocal()),
                ),
                trailing: Text(
                  ShoppingMoney.format(repayment.amountCents),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
      ],
    );
  }
}
