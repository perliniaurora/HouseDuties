import 'dart:convert';

import '../models/shopping_item.dart';

class ShoppingListChange {
  final List<ShoppingItem> items;
  final ShoppingItem? previous;
  final ShoppingItem? replacement;
  final bool changed;

  const ShoppingListChange({
    required this.items,
    this.previous,
    this.replacement,
    this.changed = true,
  });
}

/// Apply one user operation, not a stale replacement of the entire array.
/// Modern items have stable IDs. Old ID-less records use strict list matching.
class ShoppingListChanges {
  ShoppingListChanges._();

  static bool same(ShoppingItem a, ShoppingItem b) =>
      jsonEncode(a.toJson()) == jsonEncode(b.toJson());

  static bool sameList(List<ShoppingItem> a, List<ShoppingItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!same(a[i], b[i])) return false;
    }
    return true;
  }

  static Never _conflict() =>
      throw StateError('Shopping list changed. Please try again.');

  static ShoppingListChange apply({
    required List<ShoppingItem> current,
    required List<ShoppingItem> expected,
    required List<ShoppingItem> proposed,
  }) {
    if (proposed.length == expected.length + 1 &&
        sameList(expected, proposed.take(expected.length).toList())) {
      final added = proposed.last;
      if (added.purchase != null ||
          added.isBought ||
          (added.id.isNotEmpty && current.any((item) => item.id == added.id))) {
        _conflict();
      }
      return ShoppingListChange(items: [...current, added], replacement: added);
    }

    if (sameList(expected, proposed)) {
      return ShoppingListChange(items: current, changed: false);
    }

    int? oldIndex;
    ShoppingItem? replacement;
    if (proposed.length == expected.length) {
      for (var i = 0; i < expected.length; i++) {
        if (same(expected[i], proposed[i])) continue;
        if (oldIndex != null || expected[i].id != proposed[i].id) _conflict();
        oldIndex = i;
        replacement = proposed[i];
      }
    } else if (proposed.length + 1 == expected.length) {
      for (var i = 0; i < expected.length; i++) {
        final without = [...expected]..removeAt(i);
        if (sameList(without, proposed)) {
          oldIndex = i;
          break;
        }
      }
    }
    if (oldIndex == null) _conflict();
    final selected = expected[oldIndex];
    int target;
    if (selected.id.isEmpty) {
      if (!sameList(current, expected)) _conflict();
      target = oldIndex;
    } else {
      final matches = [
        for (var i = 0; i < current.length; i++)
          if (current[i].id == selected.id) i,
      ];
      if (matches.length != 1 ||
          expected.where((item) => item.id == selected.id).length != 1 ||
          !same(current[matches.single], selected)) {
        _conflict();
      }
      target = matches.single;
    }

    final updated = [...current];
    if (replacement == null) {
      if (selected.purchase != null) {
        throw StateError('Undo the purchase before deleting the product.');
      }
      updated.removeAt(target);
    } else {
      updated[target] = replacement;
    }
    return ShoppingListChange(
      items: updated,
      previous: current[target],
      replacement: replacement,
    );
  }
}
