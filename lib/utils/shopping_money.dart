class ShoppingMoney {
  ShoppingMoney._();

  static int? parseCents(String input) {
    final value = input.trim().replaceAll(',', '.');

    if (!RegExp(r'^\d{1,9}(\.\d{1,2})?$').hasMatch(value)) {
      return null;
    }

    final parts = value.split('.');

    final euros = int.parse(parts.first);
    final decimals = parts.length == 2
        ? int.parse(parts[1].padRight(2, '0'))
        : 0;

    final cents = euros * 100 + decimals;

    return cents > 0 ? cents : null;
  }

  static String format(int cents) {
    final absolute = cents.abs();
    final euros = absolute ~/ 100;
    final decimals = (absolute % 100).toString().padLeft(2, '0');
    final sign = cents < 0 ? '-' : '';

    return '$sign\u20AC$euros.$decimals';
  }
}
