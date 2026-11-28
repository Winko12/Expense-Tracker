import 'budget_math.dart';
import 'money.dart';

/// Pure helpers for savings goals.
class GoalMath {
  const GoalMath._();

  /// 0.0 .. 1.0 (a target of 0 counts as not started).
  static double progress(double saved, double target) {
    if (target <= 0) return 0;
    final r = saved / target;
    if (r < 0) return 0;
    if (r > 1) return 1;
    return r;
  }

  /// Money still needed (never negative).
  static double remaining(double saved, double target) {
    final r = roundMoney(target - saved);
    return r < 0 ? 0 : r;
  }

  /// How much to put aside per month to reach the goal by [deadline].
  /// Null when there is no deadline or the goal is already reached.
  /// A deadline in the past or this month counts as 1 month.
  static double? monthlyNeeded({
    required double saved,
    required double target,
    required DateTime? deadline,
    required DateTime now,
  }) {
    if (deadline == null) return null;
    final left = remaining(saved, target);
    if (left <= 0) return null;
    final months =
        (deadline.year - now.year) * 12 + (deadline.month - now.month);
    final m = months < 1 ? 1 : months;
    return roundMoney(left / m);
  }

  /// Keeps a saved amount between 0 and infinity (withdrawing too much stops at 0).
  static double applyChange(double saved, double change) {
    final v = roundMoney(saved + change);
    return v < 0 ? 0 : v;
  }

  /// First day of month [d] (used for deadline comparisons in the UI).
  static DateTime monthStart(DateTime d) =>
      BudgetMath.dateOnly(DateTime(d.year, d.month, 1));
}
