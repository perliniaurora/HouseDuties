
import 'package:flutter/material.dart';

class ShoppingItem {
  final String name;
  bool isBought;

  ShoppingItem({
    required this.name,
    this.isBought = false,
  });
}

class ShoppingListPage extends StatefulWidget {
  const ShoppingListPage({super.key});

  @override
  State<ShoppingListPage> createState() =>
      _ShoppingListPageState();
}

class _ShoppingListPageState extends State<ShoppingListPage> {
  final List<ShoppingItem> shoppingItems = [
    ShoppingItem(name: 'Dish soap'),
    ShoppingItem(name: 'Sponges'),
    ShoppingItem(name: 'Trash bags'),
    ShoppingItem(name: 'Bathroom cleaner'),
    ShoppingItem(name: 'Laundry detergent'),
  ];

  final TextEditingController _itemController =
      TextEditingController();

  void addItem() {
    final itemName = _itemController.text.trim();

    if (itemName.isEmpty) {
      return;
    }

    setState(() {
      shoppingItems.add(
        ShoppingItem(name: itemName),
      );
    });

    _itemController.clear();
  }

  void removeItem(ShoppingItem item) {
    setState(() {
      shoppingItems.remove(item);
    });
  }

  @override
  void dispose() {
    _itemController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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

                for (final item in shoppingItems)
                  Card(
                    child: CheckboxListTile(
                      title: Text(
                        item.name,
                        style: TextStyle(
                          decoration: item.isBought
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      value: item.isBought,
                      onChanged: (bool? value) {
                        setState(() {
                          item.isBought = value ?? false;
                        });
                      },
                      secondary: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          removeItem(item);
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
