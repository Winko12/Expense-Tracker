part of 'expense_provider.dart';

// Category budgets: limit per category and unused money carried over.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderEnvelopes on ExpenseProvider {
  Set<String> get _rolloverSet => _memo<Set<String>>('rollover', () {
    final raw = _settings.get('categoryRollover');
    if (raw is! List) return const <String>{};
    return {for (final e in raw) e.toString()};
  });

  bool isRollover(String category) => _rolloverSet.contains(category);

  void setCategoryRollover(String category, bool enabled) {
    final set = Set<String>.of(_rolloverSet);
    if (enabled) {
      set.add(category);
    } else {
      set.remove(category);
    }
    _settings.put('categoryRollover', set.toList());
    _notify();
  }

  double? categoryLimit(String category) => categoryBudgets[category];

  /// Unused money from earlier cycles (0 when carry-over is off).
  double categoryCarry(String category) => _carries[category] ?? 0;

  /// Carry-over of every category that has a limit and the switch on.
  /// One pass over the ledger buckets spending into earlier cycles (up to 24).
  Map<String, double> get _carries => _memo<Map<String, double>>('carries', () {
    final budgets = categoryBudgets;
    final rollover = _rolloverSet;
    final active = <String>{
      for (final e in budgets.entries)
        if (e.value > 0 && rollover.contains(e.key)) e.key,
    };
    if (active.isEmpty) return const <String, double>{};

    const maxCycles = 24;
    final buckets = {
      for (final c in active) c: List<double>.filled(maxCycles + 1, 0.0),
    };
    final deepest = <String, int>{};
    final calendarMonths = _budgetStartDate == null;
    final start = budgetStartDate;
    final duration = budgetDuration;
    for (final tx in _transactions) {
      if (!tx.isExpense || tx.isTransfer) continue;
      final bucket = buckets[tx.category];
      if (bucket == null) continue;
      final k = EnvelopeMath.cycleIndex(
        currentStart: start,
        date: tx.date,
        durationDays: duration,
        calendarMonths: calendarMonths,
      );
      if (k < 1 || k > maxCycles) continue;
      bucket[k] += tx.amount;
      if (k > (deepest[tx.category] ?? 0)) deepest[tx.category] = k;
    }
    final result = <String, double>{};
    for (final c in active) {
      final depth = deepest[c] ?? 0;
      if (depth == 0) continue;
      final spent = [for (var k = depth; k >= 1; k--) buckets[c]![k]];
      result[c] = EnvelopeMath.carryIn(
        limit: budgets[c]!,
        spentPreviousCycles: spent,
      );
    }
    return result;
  });

  /// Limit + carried-over money for the current cycle.
  double categoryAvailable(String category) {
    final limit = categoryBudgets[category];
    if (limit == null) return 0;
    return roundMoney(limit + categoryCarry(category));
  }

  /// Sum of all category limits (money handed out to envelopes).
  double get totalAllocated => sumMoney(categoryBudgets.values);

  /// Money you can spend this cycle that no envelope has claimed yet.
  /// Negative = more is allocated than is available.
  double get unallocated => roundMoney(spendableIncome - totalAllocated);
}
