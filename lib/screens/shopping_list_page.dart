
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

class ShoppingListPage extends ConsumerStatefulWidget {
  const ShoppingListPage({super.key});

  @override
  ConsumerState<ShoppingListPage> createState() =>
      _ShoppingListPageState();
}

class _ShoppingListPageState
    extends ConsumerState<ShoppingListPage> {

  final TextEditingController _itemController =
      TextEditingController();

  void addItem() {
    final itemName = _itemController.text.trim();

    if (itemName.isEmpty) {
      return;
    }

    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    ref.read(shoppingListProvider.notifier).addItem(
          activeGroup,
          itemName,
        );

    _itemController.clear();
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
  void dispose() {
    _itemController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup =
        ref.watch(homeGroupsProvider).activeGroup;

    final shoppingList = ref.watch(shoppingListProvider);

    if (activeGroup == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Shopping List'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Create or select a home group first.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
          ),
        ),
      );
    }

    final shoppingItems =
        shoppingList[activeGroup] ?? initialShoppingItems();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shopping List'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Shared cleaning supplies list',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Keep track of cleaning products needed at home.',
                ),

                const SizedBox(height: 16),

                for (int index = 0;
                    index < shoppingItems.length;
                    index++)
                  Card(
                    child: CheckboxListTile(
                      title: Text(
                        shoppingItems[index].name,
                        style: TextStyle(
                          decoration:
                              shoppingItems[index].isBought
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                        ),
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
                      secondary: IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                        ),
                        onPressed: () {
                          removeItem(index);
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _itemController,
                    decoration: const InputDecoration(
                      labelText: 'New cleaning product',
                      hintText: 'e.g. Glass cleaner',
                      border: OutlineInputBorder(),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      addItem();
                    },
                  ),
                ),

                const SizedBox(width: 8),

                IconButton.filled(
                  onPressed: addItem,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
