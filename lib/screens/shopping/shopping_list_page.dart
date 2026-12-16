import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/design_tokens.dart';
import '../../providers.dart';
part 'dialogs/shopping_item_dialog.dart';

enum _ShoppingItemMenuAction { edit, delete }

typedef _ShoppingItemFormData = ({String name, int quantity});

class ShoppingListPage extends ConsumerStatefulWidget {
  const ShoppingListPage({super.key});

  @override
  ConsumerState<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends ConsumerState<ShoppingListPage> {
  Future<void> addItem() async {
    final result = await showDialog<_ShoppingItemFormData>(
      context: context,
      builder: (dialogContext) {
        return const _ShoppingItemDialog(
          dialogTitle: 'New cleaning product',
          confirmLabel: 'Add',
          initialName: '',
          initialQuantity: 1,
        );
      },
    );

    if (!mounted || result == null || result.name.isEmpty) {
      return;
    }

    final activeGroup = ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    await ref
        .read(shoppingListProvider.notifier)
        .addItem(activeGroup, result.name, quantity: result.quantity);
  }

  Future<void> _editItem(
    HomeGroup activeGroup,
    int itemIndex,
    ShoppingItem currentItem,
  ) async {
    final result = await showDialog<_ShoppingItemFormData>(
      context: context,
      builder: (dialogContext) {
        return _ShoppingItemDialog(
          dialogTitle: 'Edit product',
          confirmLabel: 'Save',
          initialName: currentItem.name,
          initialQuantity: currentItem.quantity,
        );
      },
    );

    if (!mounted || result == null || result.name.isEmpty) {
      return;
    }

    if (result.name == currentItem.name &&
        result.quantity == currentItem.quantity) {
      return;
    }

    await ref
        .read(shoppingListProvider.notifier)
        .updateItem(activeGroup, itemIndex, result.name, result.quantity);
  }

  void removeItem(int itemIndex) {
    final activeGroup = ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    ref.read(shoppingListProvider.notifier).removeItem(activeGroup, itemIndex);
  }

  @override
  Widget build(BuildContext context) {
    final successColor = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSuccess
        : const Color(0xFF047857);
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;

    final shoppingList = ref.watch(shoppingListProvider);

    if (activeGroup == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            'Shopping List',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              color: Theme.of(context).cardColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shopping_cart_outlined,
                      size: 44,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No active home group',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Create or select a home group first to track shared cleaning supplies.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final shoppingItems = shoppingList[activeGroup] ?? initialShoppingItems();
    final boughtCount = shoppingItems.where((item) => item.isBought).length;
    final allBought =
        shoppingItems.isNotEmpty && boughtCount == shoppingItems.length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Shopping List',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Text(
            'Shared cleaning supplies list',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Keep track of cleaning products needed at home.',
            style: TextStyle(
              fontSize: 15,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),

          const SizedBox(height: 14),

          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: addItem,
              icon: const Icon(Icons.add, size: 20),
              label: const Text(
                'Add Product',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),

          const SizedBox(height: 18),

          Card(
            color: Theme.of(context).cardColor,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Supplies to buy',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: allBought
                              ? successColor.withValues(alpha: 0.14)
                              : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          shoppingItems.isEmpty
                              ? 'Empty'
                              : '$boughtCount/${shoppingItems.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: allBought
                                ? successColor
                                : Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (shoppingItems.isEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(18, 4, 18, 18),
                    child: Text(
                      'No items in the shopping list yet. Tap "Add Product" above to create one.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  for (
                    int index = 0;
                    index < shoppingItems.length;
                    index++
                  ) ...[
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Theme.of(context).dividerColor,
                    ),
                    CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: const EdgeInsets.only(left: 10, right: 4),
                      activeColor: Theme.of(context).colorScheme.primary,
                      checkboxShape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              shoppingItems[index].name,
                              strutStyle: const StrutStyle(
                                fontSize: 16,
                                height: 1.3,
                                forceStrutHeight: true,
                              ),
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.3,
                                color: shoppingItems[index].isBought
                                    ? Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant
                                    : Theme.of(context).colorScheme.onSurface,
                                decoration: shoppingItems[index].isBought
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                decorationColor: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (shoppingItems[index].quantity > 1) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '×${shoppingItems[index].quantity}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      value: shoppingItems[index].isBought,
                      onChanged: (bool? value) {
                        ref
                            .read(shoppingListProvider.notifier)
                            .setItemBought(activeGroup, index, value ?? false);
                      },
                      secondary: PopupMenuButton<_ShoppingItemMenuAction>(
                        icon: Icon(
                          Icons.more_vert,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        color: Theme.of(context).cardColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        onSelected: (action) {
                          switch (action) {
                            case _ShoppingItemMenuAction.edit:
                              _editItem(
                                activeGroup,
                                index,
                                shoppingItems[index],
                              );
                            case _ShoppingItemMenuAction.delete:
                              removeItem(index);
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: _ShoppingItemMenuAction.edit,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 20,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                ),
                                SizedBox(width: 10),
                                Text('Edit'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: _ShoppingItemMenuAction.delete,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Delete',
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
