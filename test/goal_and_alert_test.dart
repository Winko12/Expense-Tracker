import 'package:expense_tracker/logic/budget_alerts.dart';
import 'package:expense_tracker/logic/goal_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GoalMath', () {
    test('progress is clamped', () {
      expect(GoalMath.progress(50, 200), 0.25);
      expect(GoalMath.progress(500, 200), 1.0);
      expect(GoalMath.progress(-5, 200), 0.0);
      expect(GoalMath.progress(10, 0), 0.0);
    });
    test('remaining never negative', () {
      expect(GoalMath.remaining(50, 200), 150);
      expect(GoalMath.remaining(300, 200), 0);
    });
    test('monthly amount needed', () {
      expect(
        GoalMath.monthlyNeeded(
          saved: 0,
          target: 1200,
          deadline: DateTime(2027, 6, 30),
          now: DateTime(2026, 12, 10),
        ),
        200,
      );
      // deadline this month or in the past -> 1 month
      expect(
        GoalMath.monthlyNeeded(
          saved: 100,
          target: 400,
          deadline: DateTime(2026, 11, 30),
          now: DateTime(2026, 11, 27),
        ),
        300,
      );
      expect(
        GoalMath.monthlyNeeded(
          saved: 0,
          target: 10,
          deadline: null,
          now: DateTime(2026, 1, 1),
        ),
        isNull,
      );
      expect(
        GoalMath.monthlyNeeded(
          saved: 10,
          target: 10,
          deadline: DateTime(2027, 1, 1),
          now: DateTime(2026, 1, 1),
        ),
        isNull,
      );
    });
    test('withdrawing too much stops at 0', () {
      expect(GoalMath.applyChange(100, -250), 0);
      expect(GoalMath.applyChange(100, 50.5), 150.5);
    });
  });

  group('BudgetAlerts', () {
    test('fires once per level, upward only', () {
      expect(
        BudgetAlerts.crossed(before: 700, after: 850, limit: 1000),
        BudgetAlerts.warning,
      );
      expect(
        BudgetAlerts.crossed(before: 850, after: 900, limit: 1000),
        BudgetAlerts.none,
      );
      expect(
        BudgetAlerts.crossed(before: 900, after: 1000, limit: 1000),
        BudgetAlerts.exceeded,
      );
      expect(
        BudgetAlerts.crossed(before: 1000, after: 1200, limit: 1000),
        BudgetAlerts.none,
      );
    });
    test('jumping straight past the limit reports exceeded', () {
      expect(
        BudgetAlerts.crossed(before: 100, after: 1500, limit: 1000),
        BudgetAlerts.exceeded,
      );
    });
    test('no limit or lower spending is ignored', () {
      expect(
        BudgetAlerts.crossed(before: 0, after: 500, limit: 0),
        BudgetAlerts.none,
      );
      expect(
        BudgetAlerts.crossed(before: 900, after: 800, limit: 1000),
        BudgetAlerts.none,
      );
    });
  });
}
