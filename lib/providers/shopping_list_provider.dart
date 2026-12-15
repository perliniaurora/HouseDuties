import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/group_data.dart';
import '../models/home_group.dart';
import '../models/shopping_item.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

// SHOPPING LIST NOTIFIER (sincronizzato per tutti i gruppi dell'utente)
class ShoppingListNotifier extends Notifier<GroupShoppingMap> {
  @override
  GroupShoppingMap build() {
    ref.watch(homeGroupsProvider.select((value) {
      final ids = value.groups
          .map((group) => group.id)
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();

      return ids.join(',');
    }));

    final groups = ref.read(homeGroupsProvider).groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions = <StreamSubscription<List<ShoppingItem>>>[];
    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final sub = sync.watchShoppingList(group.id).listen(
        (items) {
          if (disposed) return;

          state = {
            ...state,
            group: items,
          };
        },
        onError: (Object error, StackTrace stackTrace) {
          if (disposed) return;
          debugPrint('Shopping list sync error: $error');
        },
      );

      subscriptions.add(sub);
    }

    ref.onDispose(() {
      disposed = true;
      for (final sub in subscriptions) {
        unawaited(sub.cancel());
      }
    });

    return {};
  }

  List<ShoppingItem> itemsFor(HomeGroup group) {
    for (final entry in state.entries) {
      if (entry.key.id == group.id) {
        return entry.value;
      }
    }
    return [];
  }

  Future<void> addItem(
    HomeGroup group,
    String itemName, {
    int quantity = 1,
  }) async {
    final name = itemName.trim();
    if (name.isEmpty || group.id.isEmpty) return;

    final safeQty = quantity < 1 ? 1 : quantity;

    final updated = [
      ...itemsFor(group),
      ShoppingItem(name: name, quantity: safeQty),
    ];

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> updateItem(
    HomeGroup group,
    int itemIndex,
    String newName,
    int newQuantity,
  ) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final safeQty = newQuantity < 1 ? 1 : newQuantity;

    final updated = List<ShoppingItem>.from(items);
    updated[itemIndex] = items[itemIndex].copyWith(
      name: trimmed,
      quantity: safeQty,
    );

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> renameItem(
    HomeGroup group,
    int itemIndex,
    String newName,
  ) async {
    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    await updateItem(
      group,
      itemIndex,
      newName,
      items[itemIndex].quantity,
    );
  }

  Future<void> removeItem(HomeGroup group, int itemIndex) async {
    if (group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items)..removeAt(itemIndex);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> setItemBought(
    HomeGroup group,
    int itemIndex,
    bool isBought,
  ) async {
    if (group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items);
    updated[itemIndex] = items[itemIndex].copyWith(isBought: isBought);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }
}

final shoppingListProvider =
    NotifierProvider<ShoppingListNotifier, GroupShoppingMap>(
  ShoppingListNotifier.new,
);
