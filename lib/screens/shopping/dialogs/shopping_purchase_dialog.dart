import 'package:flutter/material.dart';

import '../../../models/group_member.dart';
import '../../../models/shopping_item.dart';
import '../../../models/shopping_purchase.dart';
import '../../../utils/shopping_balance_calculator.dart';
import '../../../utils/shopping_money.dart';

class ShoppingPurchaseDialog extends StatefulWidget {
  final ShoppingItem item;
  final List<GroupMember> members;
  final String currentUserUid;

  const ShoppingPurchaseDialog({
    super.key,
    required this.item,
    required this.members,
    required this.currentUserUid,
  });

  @override
  State<ShoppingPurchaseDialog> createState() => _ShoppingPurchaseDialogState();
}

class _ShoppingPurchaseDialogState extends State<ShoppingPurchaseDialog> {
  final _priceController = TextEditingController();
  final _selectedUids = <String>{};

  String? _payerUid;

  @override
  void initState() {
    super.initState();

    final existingPurchase = widget.item.purchase;

    if (existingPurchase != null) {
      _priceController.text = ShoppingMoney.format(existingPurchase.totalCents)
          .replaceFirst('\u20AC', '');

      _payerUid = existingPurchase.paidBy.uid;

      _selectedUids.addAll(
        existingPurchase.splitBetween.map((member) => member.uid),
      );

      return;
    }

    if (widget.members.any((member) => member.uid == widget.currentUserUid)) {
      _payerUid = widget.currentUserUid;
    } else if (widget.members.isNotEmpty) {
      _payerUid = widget.members.first.uid;
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  ShoppingPurchase? _draftPurchase() {
    final cents = ShoppingMoney.parseCents(_priceController.text);

    if (cents == null || _payerUid == null || _selectedUids.isEmpty) {
      return null;
    }

    final payer = widget.members.firstWhere(
      (member) => member.uid == _payerUid,
    );

    final participants = widget.members
        .where((member) => _selectedUids.contains(member.uid))
        .toList();

    return ShoppingPurchase(
      totalCents: cents,
      paidBy: payer,
      splitBetween: participants,
      purchasedAt: widget.item.purchase?.purchasedAt ?? DateTime.now(),
    );
  }

  void _submit() {
    final purchase = _draftPurchase();

    if (purchase == null) return;

    Navigator.of(context).pop(purchase);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final draft = _draftPurchase();

    final shares = draft == null
        ? <String, int>{}
        : ShoppingBalanceCalculator.shares(draft);

    final invalidPrice =
        _priceController.text.trim().isNotEmpty &&
        ShoppingMoney.parseCents(_priceController.text) == null;

    return AlertDialog(
      scrollable: true,
      title: Text(widget.item.isBought ? 'Edit purchase' : 'Register purchase'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.item.name} x${widget.item.quantity}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Total price',
                prefixText: '\u20AC ',
                hintText: '0.00',
                helperText: 'Total cost for all units',
                errorText: invalidPrice ? 'Enter a valid positive price' : null,
              ),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _payerUid,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Paid by'),
              items: [
                for (final member in widget.members)
                  DropdownMenuItem(
                    value: member.uid,
                    child: Text(
                      member.displayName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                setState(() => _payerUid = value);
              },
            ),
            const SizedBox(height: 24),
            Text(
              'Split between',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Select the people sharing this purchase.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      _selectedUids.addAll(
                        widget.members.map((member) => member.uid),
                      );
                    });
                  },
                  child: const Text('Select all'),
                ),
                TextButton(
                  onPressed: () {
                    setState(_selectedUids.clear);
                  },
                  child: const Text('Clear'),
                ),
              ],
            ),
            for (final member in widget.members)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(member.displayName),
                subtitle: shares.containsKey(member.uid)
                    ? Text(ShoppingMoney.format(shares[member.uid]!))
                    : null,
                value: _selectedUids.contains(member.uid),
                onChanged: (selected) {
                  setState(() {
                    if (selected == true) {
                      _selectedUids.add(member.uid);
                    } else {
                      _selectedUids.remove(member.uid);
                    }
                  });
                },
              ),
            if (draft != null) ...[
              const Divider(),
              Text(
                'Total: ${ShoppingMoney.format(draft.totalCents)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: draft == null ? null : _submit,
          child: Text(
            widget.item.isBought ? 'Save changes' : 'Confirm purchase',
          ),
        ),
      ],
    );
  }
}
