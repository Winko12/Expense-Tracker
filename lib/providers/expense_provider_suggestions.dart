part of 'expense_provider.dart';

// Suggestions for a new entry from what was entered before.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderSuggestions on ExpenseProvider {
  TitleIndex get _titleIndex {
    final cached = _titleIndexCache;
    if (cached != null) return cached;
    final index = TitleIndex();
    // Habits of the last two years are plenty and keep this fast.
    final cutoff = BudgetMath.dayKey(
      DateTime.now().subtract(const Duration(days: 730)),
    );
    final (lo, hi) = _dayWindow(cutoff, null);
    for (var i = lo; i < hi; i++) {
      final tx = _transactions[i];
      if (tx.isTransfer) continue;
      index.add(
        title: tx.title,
        isExpense: tx.isExpense,
        category: tx.category,
        wallet: tx.paymentMethod,
        amount: tx.amount,
        date: tx.date,
      );
    }
    return _titleIndexCache = index;
  }

  /// Best guess for what the user is typing, or null. Only returns a
  /// category / wallet that still exists.
  TitleSuggestion? suggestFor(String title) {
    final s = _titleIndex.suggest(title);
    if (s == null) return null;
    final categories = s.isExpense ? expenseCategories : incomeCategories;
    if (!categories.contains(s.category) ||
        !_wallets.any((w) => w.name == s.wallet)) {
      return null;
    }
    return s;
  }
}
