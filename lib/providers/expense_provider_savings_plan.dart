part of 'expense_provider.dart';

// Monthly savings: plan, confirmation and the money kept aside.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderSavingsPlan on ExpenseProvider {
  // Each budget cycle the person confirms "I saved this month" and chooses
  // how much goes into each goal (a suggestion is prefilled). What was
  // confirmed is kept in the 'savingsLog' setting, so it can be undone and
  // is not added twice for the same cycle.

  String get _savingsCycleKey => '${BudgetMath.dayKey(budgetStartDate)}';

  Map<String, dynamic> get _savingsLog {
    final raw = _settings.get('savingsLog');
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  /// This cycle's savings amount from the Budget page.
  double get plannedSavings => _plannedLocked;

  /// Savings confirmed in cycles that started before [date]. That money is
  /// set aside for good: it is not part of what can be spent later.
  double reservedSavingsBefore(DateTime date) {
    final limit = BudgetMath.dayKey(date);
    var total = 0.0;
    for (final e in _savingsLog.entries) {
      final key = int.tryParse(e.key);
      final value = e.value;
      if (key == null || key >= limit || value is! Map) continue;
      final amount = value['total'];
      if (amount is num) total += amount.toDouble();
    }
    return roundMoney(total);
  }

  /// Amount per goal id that was confirmed for this cycle, or null.
  Map<String, double>? get confirmedSavings {
    final entry = _savingsLog[_savingsCycleKey];
    if (entry is! Map) return null;
    final parts = entry['parts'];
    if (parts is! Map) return null;
    return <String, double>{
      for (final e in parts.entries)
        if (e.value is num) e.key.toString(): (e.value as num).toDouble(),
    };
  }

  double get confirmedSavingsTotal =>
      (confirmedSavings?.values ?? const <double>[]).fold<double>(
        0,
        (a, b) => a + b,
      );

  /// Prefilled split for the confirm sheet (the person can change it).
  Map<String, double> suggestedSavingsSplit() => SavingsPlan.suggest(
    budget: plannedSavings,
    goals: [
      for (final g in _goals)
        SavingsGoalInfo(
          id: g.id,
          saved: g.savedAmount,
          target: g.targetAmount,
          deadline: g.deadline,
        ),
    ],
    now: DateTime.now(),
  );

  /// Adds [amounts] (goal id -> money) to the goals and remembers it for this
  /// cycle. Returns false if nothing was saved (already confirmed, or no
  /// amount above zero for an existing goal).
  Future<bool> confirmSavings(Map<String, double> amounts) async {
    if (confirmedSavings != null) return false;
    final parts = <String, double>{};
    for (final g in _goals) {
      final v = roundMoney(amounts[g.id] ?? 0);
      if (v > 0) parts[g.id] = v;
    }
    if (parts.isEmpty) return false;

    await AppDatabase.instance.batch(() async {
      for (final g in _goals) {
        final v = parts[g.id];
        if (v == null) continue;
        g.savedAmount = GoalMath.applyChange(g.savedAmount, v);
        await g.save();
      }
      final log = _savingsLog;
      log[_savingsCycleKey] = <String, Object?>{
        'total': roundMoney(parts.values.fold<double>(0, (a, b) => a + b)),
        'parts': parts,
      };
      await _settings.put('savingsLog', log);
    });
    loadGoals();
    return true;
  }

  /// Takes this cycle's confirmed savings back out of the goals.
  Future<void> undoSavingsConfirmation() async {
    final parts = confirmedSavings;
    if (parts == null) return;
    await AppDatabase.instance.batch(() async {
      for (final g in _goals) {
        final v = parts[g.id];
        if (v == null) continue;
        g.savedAmount = GoalMath.applyChange(g.savedAmount, -v);
        await g.save();
      }
      final log = _savingsLog;
      log.remove(_savingsCycleKey);
      await _settings.put('savingsLog', log);
    });
    loadGoals();
  }
}
