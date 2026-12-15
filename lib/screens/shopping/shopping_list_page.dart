



import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_theme.dart';
import '../../providers.dart';

enum _ShoppingItemMenuAction {
  edit,
  delete,
}

typedef _ShoppingItemFormData = ({String name, int quantity});

class ShoppingListPage extends ConsumerStatefulWidget {
  const ShoppingListPage({super.key});

  @override
  ConsumerState<ShoppingListPage> createState() =>
      _ShoppingListPageState();
}

class _ShoppingListPageState
    extends ConsumerState<ShoppingListPage> {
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

    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    await ref.read(shoppingListProvider.notifier).addItem(
          activeGroup,
          result.name,
          quantity: result.quantity,
        );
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

    await ref.read(shoppingListProvider.notifier).updateItem(
          activeGroup,
          itemIndex,
          result.name,
          result.quantity,
        );
  }

  void removeItem(int itemIndex) {
    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    ref.read(shoppingListProvider.notifier).removeItem(
          activeGroup,
          itemIndex,
        );
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup =
        ref.watch(homeGroupsProvider).activeGroup;

    final shoppingList = ref.watch(shoppingListProvider);

    if (activeGroup == null) {
      return Scaffold(
        backgroundColor: AppTheme.creamBg,
        appBar: AppBar(
          backgroundColor: AppTheme.creamBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'Shopping List',
            style: TextStyle(
              color: AppTheme.inkDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              color: AppTheme.cardBg,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: AppTheme.cardBorder),
              ),
              child: const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shopping_cart_outlined,
                      size: 44,
                      color: AppTheme.sageAccent,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No active home group',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Create or select a home group first to track shared cleaning supplies.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: AppTheme.inkMuted,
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

    final shoppingItems =
        shoppingList[activeGroup] ?? initialShoppingItems();
    final boughtCount =
        shoppingItems.where((item) => item.isBought).length;
    final allBought =
        shoppingItems.isNotEmpty && boughtCount == shoppingItems.length;

    return Scaffold(
      backgroundColor: AppTheme.creamBg,
      appBar: AppBar(
        backgroundColor: AppTheme.creamBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Shopping List',
          style: TextStyle(
            color: AppTheme.inkDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const Text(
            'Shared cleaning supplies list',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.inkDark,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Keep track of cleaning products needed at home.',
            style: TextStyle(
              fontSize: 15,
              color: AppTheme.inkMuted,
            ),
          ),

          const SizedBox(height: 14),

          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.sageAccent,
                foregroundColor: Colors.white,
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
            color: AppTheme.cardBg,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppTheme.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Supplies to buy',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.inkDark,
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
                              ? const Color(0xFFDDF0E2)
                              : const Color(0xFFEDE8DF),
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
                                ? const Color(0xFF3E7A4D)
                                : AppTheme.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (shoppingItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(18, 4, 18, 18),
                    child: Text(
                      'No items in the shopping list yet. Tap "Add Product" above to create one.',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  )
                else
                  for (int index = 0;
                      index < shoppingItems.length;
                      index++) ...[
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: AppTheme.cardBorder,
                    ),
                    CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: const EdgeInsets.only(
                        left: 10,
                        right: 4,
                      ),
                      activeColor: AppTheme.sageAccent,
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
                                    ? AppTheme.inkMuted
                                    : AppTheme.inkDark,
                                decoration: shoppingItems[index].isBought
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                decorationColor: AppTheme.inkMuted,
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
                                color: const Color(0xFFEDE8DF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '×${shoppingItems[index].quantity}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.inkMuted,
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
                            .setItemBought(
                              activeGroup,
                              index,
                              value ?? false,
                            );
                      },
                      secondary: PopupMenuButton<_ShoppingItemMenuAction>(
                        icon: const Icon(
                          Icons.more_vert,
                          color: AppTheme.inkMuted,
                        ),
                        color: AppTheme.cardBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppTheme.cardBorder),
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
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: _ShoppingItemMenuAction.edit,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 20,
                                  color: AppTheme.inkDark,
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
                                  color: Colors.red,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Delete',
                                  style: TextStyle(color: Colors.red),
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

class _ShoppingItemDialog extends StatefulWidget {
  final String dialogTitle;
  final String confirmLabel;
  final String initialName;
  final int initialQuantity;

  const _ShoppingItemDialog({
    required this.dialogTitle,
    required this.confirmLabel,
    required this.initialName,
    required this.initialQuantity,
  });

  @override
  State<_ShoppingItemDialog> createState() =>
      _ShoppingItemDialogState();
}

class _ShoppingItemDialogState extends State<_ShoppingItemDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _qtyController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _qtyController = TextEditingController(
      text: widget.initialQuantity < 1
          ? '1'
          : widget.initialQuantity.toString(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      Navigator.pop(context);
      return;
    }

    final parsedQty = int.tryParse(_qtyController.text.trim()) ?? 1;
    final quantity = parsedQty < 1 ? 1 : parsedQty;

    Navigator.pop<_ShoppingItemFormData>(
      context,
      (name: name, quantity: quantity),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Text(
        widget.dialogTitle,
        style: const TextStyle(color: AppTheme.inkDark),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Product name',
              hintText: 'e.g. Glass cleaner',
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _qtyController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Quantity',
              hintText: '1',
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.sageAccent,
          ),
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}