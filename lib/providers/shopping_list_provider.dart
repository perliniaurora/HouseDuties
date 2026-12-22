import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/group_data.dart';
import '../models/home_group.dart';
import '../models/home_groups_state.dart';
import '../models/shopping_item.dart';
import '../models/shopping_purchase.dart';
import 'home_groups_provider.dart';
import 'session_providers.dart';
import 'account_profile_provider.dart';
import 'service_providers.dart';
import 'shopping_data_provider.dart';

// SHOPPING LIST NOTIFIER (sincronizzato per tutti i gruppi dell'utente)
class ShoppingListNotifier extends Notifier<GroupShoppingMap> {
  @override
  GroupShoppingMap build() {
    final ids = ref.watch(
      homeGroupsProvider.select((state) {
        if (state.syncStatus != GroupSyncStatus.ready) return '';
        final ids =
            state.groups
                .map((group) => group.id)
                .where((id) => id.isNotEmpty)
                .toList()
              ..sort();
        return ids.join(',');
      }),
    );
    if (ids.isEmpty) return {};
    final result = <HomeGroup, List<ShoppingItem>>{};
    for (final group in ref.read(homeGroupsProvider).groups) {
      if (group.id.isEmpty) continue;
      final data = ref.watch(shoppingDataForGroupProvider(group.id));
      if (!data.isLoading && !data.hasError && data.asData != null) {
        result[group] = data.asData!.value.items;
      }
    }
    return result;
  }

  List<ShoppingItem> itemsFor(HomeGroup group) {
    for (final entry in state.entries) {
      if (entry.key.id == group.id) {
        return entry.value;
      }
    }
    return [];
  }

  List<ShoppingItem> _loadedItems(HomeGroup group) {
    final items = state[group];

    if (items == null || group.id.isEmpty) {
      throw StateError('Shopping list is not ready.');
    }

    return items;
  }

  Future<void> _save(
    HomeGroup group,
    List<ShoppingItem> expected,
    List<ShoppingItem> updated, {
    ShoppingPurchase? purchase,
  }) async {
    await ref
        .read(syncServiceProvider)
        .updateShoppingList(
          group.id,
          updated,
          expectedItems: expected,
          newPurchase: purchase,
        );
  }

  Future<void> addItem(
    HomeGroup group,
    String itemName, {
    int quantity = 1,
  }) async {
    final name = itemName.trim();

    if (name.isEmpty || group.id.isEmpty) return;

    final items = _loadedItems(group);
    final uid = ref.read(currentUserIdProvider).trim();
    final displayName = ref.read(currentUserDisplayNameProvider).trim();
    final profileName = ref.read(accountProfileProvider).name.trim();

    final updated = [
      ...items,
      ShoppingItem(
        name: name,
        quantity: quantity < 1 ? 1 : quantity,
        addedByUid: uid,
        addedByName: displayName.isNotEmpty ? displayName : profileName,
      ),
    ];

    await _save(group, items, updated);
  }

  Future<void> updateItem(
    HomeGroup group,
    int itemIndex,
    String newName,
    int newQuantity, {
    List<ShoppingItem>? expectedItems,
  }) async {
    final name = newName.trim();

    if (name.isEmpty || group.id.isEmpty) return;

    final items = expectedItems ?? _loadedItems(group);

    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items);

    updated[itemIndex] = items[itemIndex].copyWith(
      name: name,
      quantity: newQuantity < 1 ? 1 : newQuantity,
    );

    await _save(group, items, updated);
  }

  Future<void> renameItem(
    HomeGroup group,
    int itemIndex,
    String newName,
  ) async {
    final items = _loadedItems(group);

    if (itemIndex < 0 || itemIndex >= items.length) return;

    await updateItem(
      group,
      itemIndex,
      newName,
      items[itemIndex].quantity,
      expectedItems: items,
    );
  }

  Future<void> removeItem(
    HomeGroup group,
    int itemIndex, {
    List<ShoppingItem>? expectedItems,
  }) async {
    final items = expectedItems ?? _loadedItems(group);

    if (itemIndex < 0 || itemIndex >= items.length) return;

    if (items[itemIndex].purchase != null) {
      throw StateError('Purchased products belong to the purchase history.');
    }

    final updated = List<ShoppingItem>.from(items)..removeAt(itemIndex);

    await _save(group, items, updated);
  }

  Future<void> updatePurchase(
    HomeGroup group,
    int itemIndex,
    ShoppingPurchase purchase, {
    required List<ShoppingItem> expectedItems,
  }) async {
    if (itemIndex < 0 ||
        itemIndex >= expectedItems.length ||
        !expectedItems[itemIndex].isBought) {
      throw StateError('Purchase not found.');
    }

    final updated = List<ShoppingItem>.from(expectedItems);

    updated[itemIndex] = expectedItems[itemIndex].copyWith(
      purchase: purchase,
      isBought: true,
    );

    await _save(group, expectedItems, updated, purchase: purchase);
  }

  Future<void> undoPurchase(
    HomeGroup group,
    int itemIndex, {
    required List<ShoppingItem> expectedItems,
  }) async {
    if (itemIndex < 0 ||
        itemIndex >= expectedItems.length ||
        !expectedItems[itemIndex].isBought) {
      throw StateError('Purchase not found.');
    }

    final updated = List<ShoppingItem>.from(expectedItems);

    updated[itemIndex] = expectedItems[itemIndex].copyWith(isBought: false);

    await _save(group, expectedItems, updated);
  }

  Future<void> registerPurchase(
    HomeGroup group,
    int itemIndex,
    ShoppingPurchase purchase, {
    required List<ShoppingItem> expectedItems,
  }) async {
    if (itemIndex < 0 || itemIndex >= expectedItems.length) {
      throw StateError('Product not found.');
    }

    final item = expectedItems[itemIndex];

    if (item.isBought || item.purchase != null) {
      throw StateError('This product has already been purchased.');
    }

    final updated = List<ShoppingItem>.from(expectedItems);

    updated[itemIndex] = item.copyWith(isBought: true, purchase: purchase);

    await _save(group, expectedItems, updated, purchase: purchase);
  }
}

final shoppingListProvider =
    NotifierProvider<ShoppingListNotifier, GroupShoppingMap>(
      ShoppingListNotifier.new,
    );
