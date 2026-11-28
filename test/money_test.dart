import 'package:expense_tracker/logic/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('roundMoney / sumMoney', () {
    test('removes floating point noise', () {
      expect(roundMoney(0.1 + 0.2), 0.3);
      expect(sumMoney([0.1, 0.2, 0.3]), 0.6);
    });
    test('handles NaN and Infinity', () {
      expect(roundMoney(double.nan), 0.0);
      expect(roundMoney(double.infinity), 0.0);
    });
  });

  group('parseAmount', () {
    test('plain and comma separated', () {
      expect(parseAmount('1500'), 1500.0);
      expect(parseAmount('1,500'), 1500.0);
      expect(parseAmount(' 12 000.50 '), 12000.5);
    });
    test('burmese digits', () {
      expect(parseAmount('၁၂၀၀'), 1200.0);
    });
    test('invalid input returns null', () {
      expect(parseAmount(''), isNull);
      expect(parseAmount('abc'), isNull);
      expect(parseAmount(null), isNull);
    });
  });

  test('newId is unique', () {
    final ids = List.generate(500, (_) => newId()).toSet();
    expect(ids.length, 500);
  });
}
