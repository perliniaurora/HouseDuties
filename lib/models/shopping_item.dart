import 'shopping_purchase.dart';

class ShoppingItem {
  final String id;
  final String name;
  final int quantity;
  final bool isBought;
  final String addedByUid;
  final String addedByName;
  final ShoppingPurchase? purchase;

  const ShoppingItem({
    this.id = '',
    required this.name,
    this.quantity = 1,
    this.isBought = false,
    this.addedByUid = '',
    this.addedByName = '',
    this.purchase,
  }) : assert(purchase == null || isBought);

  ShoppingItem copyWith({
    String? id,
    String? name,
    int? quantity,
    bool? isBought,
    String? addedByUid,
    String? addedByName,
    ShoppingPurchase? purchase,
  }) {
    return ShoppingItem(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      isBought: purchase != null ? true : isBought ?? this.isBought,
      addedByUid: addedByUid ?? this.addedByUid,
      addedByName: addedByName ?? this.addedByName,
      purchase: purchase ?? (isBought == false ? null : this.purchase),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'quantity': quantity,
      'isBought': isBought,
      if (id.isNotEmpty) 'id': id,
      if (addedByUid.isNotEmpty) 'addedByUid': addedByUid,
      if (addedByName.isNotEmpty) 'addedByName': addedByName,
      if (purchase != null) 'purchase': purchase!.toJson(),
    };
  }

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    final rawQty = json['quantity'];

    final parsedQty = rawQty is int
        ? rawQty
        : int.tryParse(rawQty?.toString() ?? '') ?? 1;

    final purchase = ShoppingPurchase.tryFromJson(json['purchase']);

    return ShoppingItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      quantity: parsedQty < 1 ? 1 : parsedQty,
      isBought: purchase != null || (json['isBought'] as bool? ?? false),
      addedByUid: json['addedByUid'] as String? ?? '',
      addedByName: json['addedByName'] as String? ?? '',
      purchase: purchase,
    );
  }
}
