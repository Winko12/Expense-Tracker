part of 'expense_provider.dart';

// Statistics: totals, categories, trends, previous period.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderStats on ExpenseProvider {
  List<Transaction> get statsTransactions =>
      _statsCache ??= _computeStatsTransactions();

  List<Transaction> _computeStatsTransactions() {
    final now = DateTime.now();
    final today = BudgetMath.dateOnly(now);
    return _transactions.where((tx) {
      if (tx.isTransfer) return false;
      switch (_statsFilter) {
        case StatsFilter.allTime:
          return true;
        case StatsFilter.thisMonth:
          return tx.date.year == now.year && tx.date.month == now.month;
        case StatsFilter.last30Days:
          return BudgetMath.inRange(
            tx.date,
            today.subtract(const Duration(days: 29)),
            today,
          );
        case StatsFilter.budgetCycle:
          return _inBudgetCycle(tx);
        case StatsFilter.customRange:
          final range = _statsDateRange;
          if (range == null) return true;
          return BudgetMath.inRange(tx.date, range.start, range.end);
      }
    }).toList();
  }

  double get statsTotalIncome =>
      ExpenseProvider._flow(statsTransactions, expense: false);
  double get statsTotalExpense =>
      ExpenseProvider._flow(statsTransactions, expense: true);

  /// Spending in the period just before the selected one, over the same
  /// number of days, so the two can be compared fairly (this month so far
  /// against the same days of last month). null for "All Time".
  double? get statsPreviousExpense {
    final now = DateTime.now();
    final today = BudgetMath.dateOnly(now);
    final DateTime start;
    final DateTime end;
    switch (_statsFilter) {
      case StatsFilter.allTime:
        return null;
      case StatsFilter.thisMonth:
        final prevFirst = DateTime(now.year, now.month - 1, 1);
        final days = BudgetMath.daysInMonth(prevFirst);
        start = prevFirst;
        end = DateTime(
          prevFirst.year,
          prevFirst.month,
          now.day < days ? now.day : days,
        );
      case StatsFilter.last30Days:
        start = today.subtract(const Duration(days: 59));
        end = today.subtract(const Duration(days: 30));
      case StatsFilter.budgetCycle:
        final cycleStart = BudgetMath.dateOnly(budgetStartDate);
        final cycleLength = budgetDuration;
        final elapsed = (today.difference(cycleStart).inDays + 1).clamp(
          1,
          cycleLength,
        );
        start = cycleStart.subtract(Duration(days: cycleLength));
        end = start.add(Duration(days: elapsed - 1));
      case StatsFilter.customRange:
        final range = _statsDateRange;
        if (range == null) return null;
        final first = BudgetMath.dateOnly(range.start);
        final last = BudgetMath.dateOnly(range.end);
        final rangeLength = last.difference(first).inDays + 1;
        start = first.subtract(Duration(days: rangeLength));
        end = first.subtract(const Duration(days: 1));
    }
    return ExpenseProvider._flow(
      _transactions.where((tx) => BudgetMath.inRange(tx.date, start, end)),
      expense: true,
    );
  }

  Map<String, double> get statsCategoryExpenses => getStatsCategoryData(true);

  Map<String, double> getStatsCategoryData(bool isExpense) {
    final data = <String, double>{};
    for (final tx in statsTransactions) {
      if (tx.isExpense == isExpense) {
        data[tx.category] = roundMoney((data[tx.category] ?? 0) + tx.amount);
      }
    }
    return data;
  }

  void setStatsDateRange(DateTimeRange? range) {
    _statsDateRange = range;
    final box = _settings;
    if (range == null) {
      box.delete('statsStartDate');
      box.delete('statsEndDate');
      box.delete('isStatsEndToday');
    } else {
      final today = BudgetMath.dateOnly(DateTime.now());
      final pickedEnd = BudgetMath.dateOnly(range.end);
      box.put('statsStartDate', range.start.millisecondsSinceEpoch);
      box.put('statsEndDate', range.end.millisecondsSinceEpoch);
      box.put('isStatsEndToday', pickedEnd.isAtSameMomentAs(today));
    }
    _notify();
  }

  void setStatsFilterMode(StatsFilter mode, {DateTimeRange? customRange}) {
    _statsFilter = mode;
    _settings.put('statsFilterMode', mode.label);
    if (customRange != null) {
      _statsDateRange = customRange;
      _settings.put('statsStartDate', customRange.start.millisecondsSinceEpoch);
      _settings.put('statsEndDate', customRange.end.millisecondsSinceEpoch);
    }
    _notify();
  }

  /// End-of-month balance of one wallet for the last [months] months
  /// (oldest first). Used by the wallet trend chart.
  List<MapEntry<DateTime, double>> walletBalanceHistory(
    String wallet, {
    int months = 6,
  }) {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month - (months - 1), 1);
    final firstIndex = first.year * 12 + first.month;
    var running = 0.0; // everything before the window
    final deltas = List<double>.filled(months, 0.0);
    for (final tx in _transactions) {
      if (tx.paymentMethod != wallet) continue;
      final signed = tx.isExpense ? -tx.amount : tx.amount;
      final index = tx.date.year * 12 + tx.date.month - firstIndex;
      if (index < 0) {
        running += signed;
      } else if (index < months) {
        deltas[index] += signed;
      }
    }
    final result = <MapEntry<DateTime, double>>[];
    for (var i = 0; i < months; i++) {
      running += deltas[i];
      result.add(
        MapEntry(DateTime(first.year, first.month + i, 1), roundMoney(running)),
      );
    }
    return result;
  }

  /// Income / expense per month for the last [months] months (oldest first).
  List<MonthTotals> monthlyTrend({int months = 6}) {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month - (months - 1), 1);
    final firstIndex = first.year * 12 + first.month;
    final income = List<double>.filled(months, 0.0);
    final expense = List<double>.filled(months, 0.0);
    // Only the rows newer than the first month of the window.
    final (lo, hi) = _dayWindow(BudgetMath.dayKey(first), null);
    for (var i = lo; i < hi; i++) {
      final tx = _transactions[i];
      if (tx.isTransfer) continue;
      final index = tx.date.year * 12 + tx.date.month - firstIndex;
      if (index < 0 || index >= months) continue;
      if (tx.isExpense) {
        expense[index] += tx.amount;
      } else {
        income[index] += tx.amount;
      }
    }
    return [
      for (var i = 0; i < months; i++)
        MonthTotals(
          DateTime(first.year, first.month + i, 1),
          roundMoney(income[i]),
          roundMoney(expense[i]),
        ),
    ];
  }
}
