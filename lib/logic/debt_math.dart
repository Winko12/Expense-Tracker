import 'budget_math.dart';
import 'money.dart';

enum DueStatus { none, overdue, today, soon, later }

class DebtMath {
  const DebtMath._();

  static double remaining(double amount, double paid) {
    final r = roundMoney(amount - paid);
    return r < 0 ? 0 : r;
  }

  /// 0..1 repayment progress.
  static double progress(double amount, double paid) {
    if (amount <= 0) return 0;
    final r = paid / amount;
    return r < 0 ? 0 : (r > 1 ? 1 : r);
  }

  /// Where a due date stands today. "soon" = within 3 days.
  static DueStatus dueStatus(DateTime? due, DateTime now) {
    if (due == null) return DueStatus.none;
    final days = BudgetMath.epochDay(due) - BudgetMath.epochDay(now);
    if (days < 0) return DueStatus.overdue;
    if (days == 0) return DueStatus.today;
    if (days <= 3) return DueStatus.soon;
    return DueStatus.later;
  }

  /// Days until the due date (negative = overdue).
  static int daysUntil(DateTime due, DateTime now) =>
      BudgetMath.epochDay(due) - BudgetMath.epochDay(now);

  /// "Aung " and "aung" are the same person.
  static String personKey(String name) => name.trim().toLowerCase();
}
