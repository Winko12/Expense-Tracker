part of 'expense_provider.dart';

// Weekly / monthly / yearly reports and the report reminder.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderReports on ExpenseProvider {
  /// Weekly / monthly / yearly report for the period that contains [anchor].
  PeriodReport reportFor(ReportPeriod period, DateTime anchor) {
    final key = 'report:${period.index}:${BudgetMath.dayKey(anchor)}';
    return _memo<PeriodReport>(key, () {
      final prevStart = ReportMath.periodStart(
        period,
        ReportMath.shift(period, anchor, -1),
      );
      final (lo, hi) = _dayWindow(
        BudgetMath.dayKey(prevStart),
        BudgetMath.dayKey(ReportMath.periodEnd(period, anchor)),
      );
      return ReportMath.build(
        transactions: _transactions.sublist(lo, hi),
        period: period,
        anchor: anchor,
        now: DateTime.now(),
      );
    });
  }

  /// 0 = off, 1 = weekly (Monday), 2 = monthly (1st). Returns false when
  /// the notification permission was refused.
  Future<bool> setReportReminder(int mode) async {
    final scheduler = reportReminderScheduler;
    if (scheduler != null) {
      final ok = await scheduler(
        mode,
        t('Your report is ready'),
        t('Open Expense Tracker to see how your spending went.'),
      );
      if (!ok && mode != 0) return false;
    }
    _reportReminder = mode;
    await _settings.put('reportReminder', mode);
    _notify();
    return true;
  }

  /// Re-applies the saved report reminder (call at start-up).
  Future<void> syncReportReminder() async {
    final scheduler = reportReminderScheduler;
    if (scheduler == null) return;
    await scheduler(
      _reportReminder,
      t('Your report is ready'),
      t('Open Expense Tracker to see how your spending went.'),
    );
  }
}
