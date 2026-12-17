import 'package:flutter/material.dart';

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

    final pendingCount = items.where((item) => !item.isBought).length;

    return ListView(
      primary: false,
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$pendingCount products to buy',
                style: theme.textTheme.titleLarge,
              ),
            ),
            FilledButton.icon(
              onPressed: busy ? null : onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add product'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (pendingCount == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Text('No products to buy.')),
          ),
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
                        color: theme.colorScheme.primary,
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
