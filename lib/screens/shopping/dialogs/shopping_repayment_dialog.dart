import 'package:flutter/material.dart';

import '../../../models/group_member.dart';
import '../../../utils/shopping_money.dart';

class ShoppingRepaymentDialog extends StatefulWidget {
  final GroupMember fromMember;
  final GroupMember toMember;
  final int maxCents;

  const ShoppingRepaymentDialog({
    super.key,
    required this.fromMember,
    required this.toMember,
    required this.maxCents,
  });

  @override
  State<ShoppingRepaymentDialog> createState() =>
      _ShoppingRepaymentDialogState();
}

class _ShoppingRepaymentDialogState extends State<ShoppingRepaymentDialog> {
  late final TextEditingController _amountController;

  @override
  void initState() {
    super.initState();

    _amountController = TextEditingController(
      text: ShoppingMoney.format(widget.maxCents).replaceFirst('\u20AC', ''),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cents = ShoppingMoney.parseCents(_amountController.text);

    final valid = cents != null && cents <= widget.maxCents;

    return AlertDialog(
      scrollable: true,
      title: const Text('Record repayment'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('From: ${widget.fromMember.displayName}'),
          const SizedBox(height: 8),
          Text('To: ${widget.toMember.displayName}'),
          const SizedBox(height: 8),
          Text(
            'Outstanding: ${ShoppingMoney.format(widget.maxCents)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Amount repaid',
              prefixText: '\u20AC ',
              errorText: valid
                  ? null
                  : 'Enter an amount within the outstanding balance.',
            ),
          ),
          const SizedBox(height: 16),
          const Text('Only confirm if the money has already been transferred.'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop<int>(context, cents) : null,
          child: const Text('Record repayment'),
        ),
      ],
    );
  }
}
