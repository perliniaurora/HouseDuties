import 'package:flutter/material.dart';

import '../../../models/shopping_item.dart';
import '../../../utils/shopping_balance_calculator.dart';
import '../../../utils/shopping_money.dart';

enum _PurchaseAction { editProduct, editPurchase, undoPurchase }

class ShoppingHistoryList extends StatelessWidget {
  final List<ShoppingItem> items;
  final bool busy;
  final ValueChanged<int> onEditProduct;
  final ValueChanged<int> onEditPurchase;
  final ValueChanged<int> onUndoPurchase;

  const ShoppingHistoryList({
    super.key,
    required this.items,
    required this.busy,
    required this.onEditProduct,
    required this.onEditPurchase,
    required this.onUndoPurchase,
  });

  @override
  Widget build(BuildContext context) {
    final purchased =
        items.asMap().entries.where((entry) => entry.value.isBought).toList()
          ..sort((first, second) {
            final firstDate = first.value.purchase?.purchasedAt;
            final secondDate = second.value.purchase?.purchasedAt;

            if (firstDate == null) return secondDate == null ? 0 : 1;
            if (secondDate == null) return -1;

            return secondDate.compareTo(firstDate);
          });

    if (purchased.isEmpty) {
      return const Center(child: Text('No purchases yet.'));
    }

    return ListView(
      primary: false,
      padding: const EdgeInsets.all(20),
      children: [
        for (final entry in purchased)
          _PurchaseCard(
            item: entry.value,
            busy: busy,
            onEditProduct: () => onEditProduct(entry.key),
            onEditPurchase: () => onEditPurchase(entry.key),
            onUndoPurchase: () => onUndoPurchase(entry.key),
          ),
      ],
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  final ShoppingItem item;
  final bool busy;
  final VoidCallback onEditProduct;
  final VoidCallback onEditPurchase;
  final VoidCallback onUndoPurchase;

  const _PurchaseCard({
    required this.item,
    required this.busy,
    required this.onEditProduct,
    required this.onEditPurchase,
    required this.onUndoPurchase,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final purchase = item.purchase;

    final shares = purchase == null
        ? <String, int>{}
        : ShoppingBalanceCalculator.shares(purchase);

    return Card(
      color: theme.cardColor,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.name} x${item.quantity}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (purchase != null)
                  Text(
                    ShoppingMoney.format(purchase.totalCents),
                    style: theme.textTheme.titleMedium,
                  ),
                PopupMenuButton<_PurchaseAction>(
                  enabled: !busy,
                  onSelected: (action) {
                    switch (action) {
                      case _PurchaseAction.editProduct:
                        onEditProduct();
                      case _PurchaseAction.editPurchase:
                        onEditPurchase();
                      case _PurchaseAction.undoPurchase:
                        onUndoPurchase();
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: _PurchaseAction.editProduct,
                      child: Text('Edit product'),
                    ),
                    PopupMenuItem(
                      value: _PurchaseAction.editPurchase,
                      child: Text(
                        purchase == null
                            ? 'Add purchase details'
                            : 'Edit purchase',
                      ),
                    ),
                    const PopupMenuItem(
                      value: _PurchaseAction.undoPurchase,
                      child: Text('Move back to To buy'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (purchase == null)
              const Text('Purchase details unavailable.')
            else ...[
              Text(
                'Paid by ${purchase.paidBy.displayName}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                MaterialLocalizations.of(context)
                    .formatMediumDate(purchase.purchasedAt.toLocal()),
              ),
              const Divider(height: 24),
              const Text(
                'Split between',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final member in purchase.splitBetween)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(member.displayName)),
                      Text(ShoppingMoney.format(shares[member.uid]!)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
