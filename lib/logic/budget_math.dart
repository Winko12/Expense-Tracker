import 'money.dart';

/// Pure budget helpers (no Flutter / Hive) so they can be unit tested.
class BudgetMath {
  const BudgetMath._();

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Days left in the cycle INCLUDING today. 0 when the cycle is over.
  static int daysLeft(DateTime now, DateTime cycleEnd) {
    final today = dateOnly(now);
    final end = dateOnly(cycleEnd);
    if (today.isAfter(end)) return 0;
    return end.difference(today).inDays + 1;
  }

  /// Safe amount to spend per day. Never divides by zero.
  static double safeDailyLimit(double remainingBalance, int daysLeft) {
    if (remainingBalance <= 0 || daysLeft <= 0) return 0;
    return roundMoney(remainingBalance / daysLeft);
  }

  /// Savings that are locked away, clamped to [0, available].
  static double lockedSavings({
    required double income,
    required double available,
    required double savingsValue,
    required bool isPercentage,
  }) {
    final locked = isPercentage ? income * (savingsValue / 100) : savingsValue;
    if (locked < 0) return 0;
    if (locked > available) return roundMoney(available < 0 ? 0 : available);
    return roundMoney(locked);
  }

  /// True when [date] is inside [start]..[end] (both inclusive, by day).
  static bool inRange(DateTime date, DateTime start, DateTime end) {
    final d = dateOnly(date);
    return !d.isBefore(dateOnly(start)) && !d.isAfter(dateOnly(end));
  }

  /// Last day of the month that contains [d].
  static int daysInMonth(DateTime d) => DateTime(d.year, d.month + 1, 0).day;

  /// Adds [months] to [d], clamping the day (31 Jan + 1 month = 28/29 Feb).
  static DateTime addMonths(DateTime d, int months) {
    final total = d.month - 1 + months;
    final year = d.year + (total / 12).floor();
    final month = total % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    final day = d.day > lastDay ? lastDay : d.day;
    return DateTime(year, month, day);
  }
}
