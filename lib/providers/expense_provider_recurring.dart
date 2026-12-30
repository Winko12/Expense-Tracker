part of 'expense_provider.dart';

// Repeating bills and income.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderRecurring on ExpenseProvider {
  List<RecurringItem> get recurringItems => _recurring;

  void loadRecurring() {
    _recurring = _recurringBox.values.toList();
    _recurring.sort((a, b) => a.title.compareTo(b.title));
    _notify();
  }

  DateTime nextOccurrenceOf(RecurringItem item) => RecurringMath.nextOccurrence(
    start: item.startDate,
    frequency: item.frequency,
    interval: item.intervalCount,
    now: DateTime.now(),
  );

  /// "Weekly", "Every 19 days", "Every 3 months", ... in the app language.
  String recurringLabel(int frequency, int interval) {
    final n = RecurringMath.clampInterval(interval);
    if (n == 1) {
      return t(switch (frequency) {
        RecurringMath.daily => 'Daily',
        RecurringMath.weekly => 'Weekly',
        RecurringMath.yearly => 'Yearly',
        _ => 'Monthly',
      });
    }
    return tf(
      switch (frequency) {
        RecurringMath.daily => 'Every {n} days',
        RecurringMath.weekly => 'Every {n} weeks',
        RecurringMath.yearly => 'Every {n} years',
        _ => 'Every {n} months',
      },
      {'n': '$n'},
    );
  }

  Future<void> addRecurring(RecurringItem item) async {
    item.amount = roundMoney(item.amount);
    await _recurringBox.add(item);
    loadRecurring();
    await applyRecurring();
  }

  Future<void> updateRecurring(RecurringItem item) async {
    item.amount = roundMoney(item.amount);
    await item.save();
    loadRecurring();
    await applyRecurring();
  }

  Future<void> deleteRecurring(RecurringItem item) async {
    await item.delete();
    loadRecurring();
  }

  /// Creates a transaction for every occurrence that is due and not yet
  /// generated. Safe to call often. Returns how many were created.
  Future<int> applyRecurring({DateTime? now}) async {
    final existingIds = _txBox.values.map((tx) => tx.id).toSet();
    var created = 0;
    for (final item in _recurringBox.values.toList()) {
      if (!item.isActive) continue;
      final due = RecurringMath.dueDates(
        start: item.startDate,
        frequency: item.frequency,
        interval: item.intervalCount,
        lastGenerated: item.lastGenerated,
        now: now ?? DateTime.now(),
      );
      if (due.isEmpty) continue;
      for (final date in due) {
        final id = 'rec_${item.id}_${date.year}${date.month}${date.day}';
        if (existingIds.contains(id)) continue;
        await _txBox.add(
          Transaction(
            id: id,
            title: item.title,
            amount: item.amount,
            date: date,
            isExpense: item.isExpense,
            category: item.category,
            paymentMethod: item.paymentMethod,
          ),
        );
        existingIds.add(id);
        created++;
      }
      item.lastGenerated = due.last;
      await item.save();
    }
    if (created > 0) loadTransactions();
    return created;
  }
}
