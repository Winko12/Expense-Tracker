import 'budget_math.dart';

/// Pure scheduling helpers for recurring transactions.
class RecurringMath {
  const RecurringMath._();

  static const int weekly = 0;
  static const int monthly = 1;
  static const int daily = 2;
  static const int yearly = 3;

  /// Largest "every N" the form accepts.
  static const int maxInterval = 999;

  /// Unit + interval = the schedule: unit [frequency], every [interval] of it.
  /// (weekly, 1) = every week, (daily, 19) = every 19 days,
  /// (monthly, 3) = every 3 months, (yearly, 1) = every year.
  static int clampInterval(int value) =>
      value < 1 ? 1 : (value > maxInterval ? maxInterval : value);

  /// The [index]-th occurrence (0 = the start date itself).
  /// Monthly occurrences keep the original day-of-month (clamped), so a rule
  /// that starts on the 31st does not drift to the 28th forever.
  static DateTime occurrence(
    DateTime start,
    int frequency,
    int index, {
    int interval = 1,
  }) {
    final s = BudgetMath.dateOnly(start);
    final n = clampInterval(interval) * index;
    if (frequency == daily) return DateTime(s.year, s.month, s.day + n);
    if (frequency == weekly) return DateTime(s.year, s.month, s.day + 7 * n);
    if (frequency == yearly) return BudgetMath.addMonths(s, 12 * n);
    return BudgetMath.addMonths(s, n);
  }

  /// All occurrences that are due (on or before today) and newer than
  /// [lastGenerated].
  static List<DateTime> dueDates({
    required DateTime start,
    required int frequency,
    required DateTime? lastGenerated,
    required DateTime now,
    int interval = 1,
    int maxCount = 5000,
  }) {
    final today = BudgetMath.dateOnly(now);
    final last = lastGenerated == null
        ? null
        : BudgetMath.dateOnly(lastGenerated);
    final result = <DateTime>[];
    for (var i = 0; i < maxCount; i++) {
      final d = occurrence(start, frequency, i, interval: interval);
      if (d.isAfter(today)) break;
      if (last != null && !d.isAfter(last)) continue;
      result.add(d);
    }
    return result;
  }

  /// First occurrence strictly after today.
  static DateTime nextOccurrence({
    required DateTime start,
    required int frequency,
    required DateTime now,
    int interval = 1,
    int maxCount = 5000,
  }) {
    final today = BudgetMath.dateOnly(now);
    var d = occurrence(start, frequency, 0, interval: interval);
    for (var i = 1; i <= maxCount && !d.isAfter(today); i++) {
      d = occurrence(start, frequency, i, interval: interval);
    }
    return d;
  }
}
