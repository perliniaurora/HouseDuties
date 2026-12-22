import 'shopping_item.dart';
import 'shopping_repayment.dart';

/// Both financial inputs must originate from the same group document.
class ShoppingGroupData {
  final List<ShoppingItem> items;
  final List<ShoppingRepayment> repayments;

  ShoppingGroupData({
    required List<ShoppingItem> items,
    required List<ShoppingRepayment> repayments,
  }) : items = List.unmodifiable(items),
       repayments = List.unmodifiable(repayments);

  factory ShoppingGroupData.fromGroup(Map<String, dynamic> data) {
    return ShoppingGroupData(
      items: decodeItems(data['shoppingList']),
      repayments: decodeRepayments(data['shoppingRepayments']),
    );
  }

  static List<ShoppingItem> decodeItems(Object? raw) {
    if (raw is! List) throw StateError('Shopping list unavailable.');
    final result = <ShoppingItem>[];
    for (final entry in raw) {
      if (entry is! Map || entry['name'] is! String) {
        throw StateError('Invalid shopping product.');
      }
      final item = ShoppingItem.fromJson(Map<String, dynamic>.from(entry));
      // Never silently erase a malformed financial record on the next save.
      if (entry['purchase'] != null && item.purchase == null) {
        throw StateError('Invalid purchase record.');
      }
      result.add(item);
    }
    return result;
  }

  static List<ShoppingRepayment> decodeRepayments(Object? raw) {
    if (raw == null) return [];
    if (raw is! List || raw.any((entry) => entry is! Map)) {
      throw StateError('Shopping repayments unavailable.');
    }
    return [
      for (final entry in raw)
        ShoppingRepayment.fromJson(Map<String, dynamic>.from(entry as Map)),
    ];
  }
}
