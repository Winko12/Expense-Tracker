import 'package:expense_tracker/logic/money_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('groups thousands and rounds', () {
    const f = MoneyFormat('Ks');
    expect(f.format(0), 'Ks 0');
    expect(f.format(999), 'Ks 999');
    expect(f.format(1000), 'Ks 1,000');
    expect(f.format(1234567.6), 'Ks 1,234,568');
    expect(f.format(-5000), '-Ks 5,000');
  });
  test('privacy mode hides the number', () {
    const f = MoneyFormat('Ks', masked: true);
    expect(f.format(123456), 'Ks ••••');
    expect(f.format(-5), 'Ks ••••');
  });
  test('bad numbers do not crash', () {
    const f = MoneyFormat('\$');
    expect(f.format(double.nan), '\$ 0');
    expect(f.format(double.infinity), '\$ 0');
  });
}
