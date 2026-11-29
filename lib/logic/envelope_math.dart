import 'budget_math.dart';
import 'money.dart';

class CycleRange {
  final DateTime start;
  final DateTime end;
  const CycleRange(this.start, this.end);
}

/// Envelope budgeting helpers: unused money of a category can roll over
/// into the next cycle.
class EnvelopeMath {
  const EnvelopeMath._();

  /// Money carried into the current cycle. [spentPreviousCycles] is the
  /// spending of each earlier cycle, OLDEST FIRST. Overspending does not
  /// create a debt: the carry never goes below zero.
  static double carryIn({
    required double limit,
    required List<double> spentPreviousCycles,
  }) {
    if (limit <= 0) return 0;
    var carry = 0.0;
    for (final spent in spentPreviousCycles) {
      carry = roundMoney(limit + carry - spent);
      if (carry < 0) carry = 0;
    }
    return carry;
  }

  /// Which earlier cycle [date] belongs to: 1 = the cycle just before the
  /// current one, 2 = the one before that ... 0 = the current or a future
  /// cycle. Matches [previousCycle] exactly, without building ranges.
  static int cycleIndex({
    required DateTime currentStart,
    required DateTime date,
    required int durationDays,
    required bool calendarMonths,
  }) {
    if (calendarMonths) {
      final k =
          (currentStart.year * 12 + currentStart.month) -
          (date.year * 12 + date.month);
      return k < 1 ? 0 : k;
    }
    final diff = BudgetMath.epochDay(currentStart) - BudgetMath.epochDay(date);
    if (diff <= 0 || durationDays <= 0) return 0;
    return (diff + durationDays - 1) ~/ durationDays;
  }

  /// The [k]-th cycle before the current one (1 = the one just before).
  /// With [calendarMonths] the cycles are calendar months, otherwise they
  /// are [durationDays] long.
  static CycleRange previousCycle({
    required DateTime currentStart,
    required int durationDays,
    required bool calendarMonths,
    required int k,
  }) {
    if (calendarMonths) {
      final start = DateTime(currentStart.year, currentStart.month - k, 1);
      final end = DateTime(start.year, start.month + 1, 0);
      return CycleRange(start, end);
    }
    final start = DateTime(
      currentStart.year,
      currentStart.month,
      currentStart.day - k * durationDays,
    );
    final end = DateTime(start.year, start.month, start.day + durationDays - 1);
    return CycleRange(start, end);
  }
}
