import 'budget_math.dart';

/// Pure scheduling helpers for recurring transactions.
class RecurringMath {
  const RecurringMath._();

  static const int weekly = 0;
  static const int monthly = 1;

  /// The [index]-th occurrence (0 = the start date itself).
  /// Monthly occurrences keep the original day-of-month (clamped), so a rule
  /// that starts on the 31st does not drift to the 28th forever.
  static DateTime occurrence(DateTime start, int frequency, int index) {
    final s = BudgetMath.dateOnly(start);
    if (frequency == weekly) {
      return DateTime(s.year, s.month, s.day + 7 * index);
    }
    return BudgetMath.addMonths(s, index);
  }

  /// All occurrences that are due (on or before today) and newer than
  /// [lastGenerated].
  static List<DateTime> dueDates({
    required DateTime start,
    required int frequency,
    required DateTime? lastGenerated,
    required DateTime now,
    int maxCount = 5000,
  }) {
    final today = BudgetMath.dateOnly(now);
    final last = lastGenerated == null
        ? null
        : BudgetMath.dateOnly(lastGenerated);
    final result = <DateTime>[];
    for (var i = 0; i < maxCount; i++) {
      final d = occurrence(start, frequency, i);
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
    int maxCount = 5000,
  }) {
    final today = BudgetMath.dateOnly(now);
    var d = occurrence(start, frequency, 0);
    for (var i = 1; i <= maxCount && !d.isAfter(today); i++) {
      d = occurrence(start, frequency, i);
    }
    return d;
  }
}
