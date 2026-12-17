import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/utils/shopping_money.dart';

void main() {
  test('Parses decimal prices', () {
    expect(ShoppingMoney.parseCents('12.50'), 1250);
    expect(ShoppingMoney.parseCents('12,50'), 1250);
  });

  test('Parses whole euros', () {
    expect(ShoppingMoney.parseCents('12'), 1200);
  });

  test('Parses a single decimal digit', () {
    expect(ShoppingMoney.parseCents('12.5'), 1250);
  });

  test('Rejects invalid and non-positive prices', () {
    for (final value in ['', 'abc', '0', '-5', '12.345']) {
      expect(ShoppingMoney.parseCents(value), isNull);
    }
  });

  test('Formats positive and negative balances', () {
    expect(ShoppingMoney.format(1250), '\u20AC12.50');
    expect(ShoppingMoney.format(-1250), '-\u20AC12.50');
    expect(ShoppingMoney.format(0), '\u20AC0.00');
  });
}
