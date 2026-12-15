// SHOPPING ITEM MODEL
class ShoppingItem {
  final String name;
  final int quantity;
  final bool isBought;

  const ShoppingItem({
    required this.name,
    this.quantity = 1,
    this.isBought = false,
  });

  ShoppingItem copyWith({
    String? name,
    int? quantity,
    bool? isBought,
  }) {
    return ShoppingItem(
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      isBought: isBought ?? this.isBought,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'quantity': quantity,
      'isBought': isBought,
    };
  }

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    final rawQty = json['quantity'];
    final parsedQty = rawQty is int
        ? rawQty
        : int.tryParse(rawQty?.toString() ?? '') ?? 1;

    return ShoppingItem(
      name: json['name'] as String? ?? '',
      quantity: parsedQty < 1 ? 1 : parsedQty,
      isBought: json['isBought'] as bool? ?? false,
    );
  }
}
