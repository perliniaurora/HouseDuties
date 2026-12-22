import 'package:flutter/material.dart';

import '../../../widgets/adaptive_layout.dart';

import '../../../constants/design_tokens.dart';
import '../../../models/shopping_item.dart';

enum _ItemAction { edit, delete }

class ShoppingPendingList extends StatelessWidget {
  final List<ShoppingItem> items;
  final bool busy;
  final VoidCallback onAdd;
  final ValueChanged<int> onBuy;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;

  const ShoppingPendingList({
    super.key,
    required this.items,
    required this.busy,
    required this.onAdd,
    required this.onBuy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final pendingCount = items.where((item) => !item.isBought).length;

    return AdaptiveCardList(
      header: [
        Text(
          '$pendingCount products to buy',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: busy ? null : onAdd,
            icon: const Icon(Icons.add, size: 19),
            label: const Text(
              'Add product',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (pendingCount == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No products to buy.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
      ],
      cards: [
        for (var index = 0; index < items.length; index++)
          if (!items[index].isBought)
            Card(
              color: theme.cardColor,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.dividerColor),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.shopping_basket_outlined,
                        color: AppColors.warningFor(theme.brightness),
                      ),
                      title: Text(
                        items[index].name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Quantity: ${items[index].quantity}\n'
                        'Added by: ${items[index].addedByName.isEmpty ? 'Unknown' : items[index].addedByName}',
                      ),
                      trailing: PopupMenuButton<_ItemAction>(
                        enabled: !busy,
                        onSelected: (action) {
                          switch (action) {
                            case _ItemAction.edit:
                              onEdit(index);
                            case _ItemAction.delete:
                              onDelete(index);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: _ItemAction.edit,
                            child: Text('Edit'),
                          ),
                          PopupMenuItem(
                            value: _ItemAction.delete,
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: busy ? null : () => onBuy(index),
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Register purchase'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
