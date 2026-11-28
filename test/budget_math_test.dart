import 'package:expense_tracker/logic/budget_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('daysLeft', () {
    test('includes today', () {
      expect(
        BudgetMath.daysLeft(DateTime(2026, 1, 10), DateTime(2026, 1, 31)),
        22,
      );
    });
    test('last day is 1', () {
      expect(
        BudgetMath.daysLeft(DateTime(2026, 1, 31, 22), DateTime(2026, 1, 31)),
        1,
      );
    });
    test('cycle over is 0', () {
      expect(
        BudgetMath.daysLeft(DateTime(2026, 2, 1), DateTime(2026, 1, 31)),
        0,
      );
    });
  });

  group('safeDailyLimit', () {
    test('never divides by zero', () {
      expect(BudgetMath.safeDailyLimit(1000, 0), 0);
    });
    test('negative balance is 0', () {
      expect(BudgetMath.safeDailyLimit(-5, 3), 0);
    });
    test('normal case', () {
      expect(BudgetMath.safeDailyLimit(3000, 3), 1000);
    });
  });

  group('lockedSavings', () {
    test('percentage', () {
      expect(
        BudgetMath.lockedSavings(
          income: 1000,
          available: 5000,
          savingsValue: 20,
          isPercentage: true,
        ),
        200,
      );
    });
    test('fixed amount capped by available', () {
      expect(
        BudgetMath.lockedSavings(
          income: 1000,
          available: 300,
          savingsValue: 500,
          isPercentage: false,
        ),
        300,
      );
    });
    test('negative is 0', () {
      expect(
        BudgetMath.lockedSavings(
          income: 1000,
          available: 300,
          savingsValue: -5,
          isPercentage: false,
        ),
        0,
      );
    });
  });

  group('inRange / addMonths', () {
    test('inclusive range by day', () {
      final s = DateTime(2026, 1, 1), e = DateTime(2026, 1, 31);
      expect(BudgetMath.inRange(DateTime(2026, 1, 31, 23, 59), s, e), isTrue);
      expect(BudgetMath.inRange(DateTime(2026, 2, 1), s, e), isFalse);
    });
    test('addMonths clamps day', () {
      expect(
        BudgetMath.addMonths(DateTime(2026, 1, 31), 1),
        DateTime(2026, 2, 28),
      );
      expect(
        BudgetMath.addMonths(DateTime(2026, 12, 15), 1),
        DateTime(2027, 1, 15),
      );
      expect(
        BudgetMath.addMonths(DateTime(2026, 1, 15), -1),
        DateTime(2025, 12, 15),
      );
    });
  });
}
