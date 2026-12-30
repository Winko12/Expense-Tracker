part of 'expense_provider.dart';

// Categories: add / rename / delete.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderCategories on ExpenseProvider {
  List<String> get expenseCategories =>
      _categories.where((c) => c.isExpense).map((c) => c.name).toList();
  List<String> get incomeCategories =>
      _categories.where((c) => !c.isExpense).map((c) => c.name).toList();
  List<CategoryItem> get rawCategories => _categories;

  void loadCategories() {
    final box = _catBox;
    if (box.isEmpty) {
      box.addAll([
        CategoryItem(id: '1', name: 'Food', isExpense: true),
        CategoryItem(id: '2', name: 'Transport', isExpense: true),
        CategoryItem(id: '3', name: 'Shopping', isExpense: true),
        CategoryItem(id: '4', name: 'Bills', isExpense: true),
        CategoryItem(id: '5', name: 'Entertainment', isExpense: true),
        CategoryItem(id: '6', name: 'Other', isExpense: true),
        CategoryItem(id: '7', name: 'Salary', isExpense: false),
        CategoryItem(id: '8', name: 'Gift', isExpense: false),
        CategoryItem(id: '9', name: 'Investment', isExpense: false),
      ]);
    }
    _categories = box.values.toList();
    _notify();
  }

  bool _categoryNameTaken(
    String name,
    bool isExpense, {
    CategoryItem? except,
  }) => _categories.any(
    (c) =>
        c != except &&
        c.isExpense == isExpense &&
        c.name.toLowerCase() == name.toLowerCase(),
  );

  /// Returns false when the name is empty or already used for that type.
  Future<bool> addCategory(CategoryItem category) async {
    category.name = category.name.trim();
    if (category.name.isEmpty ||
        _categoryNameTaken(category.name, category.isExpense)) {
      return false;
    }
    await _catBox.add(category);
    loadCategories();
    return true;
  }

  /// Renames the category everywhere (transactions, recurring rules, limits).
  Future<bool> updateCategory(CategoryItem category, String newName) async {
    final name = newName.trim();
    if (name.isEmpty ||
        _categoryNameTaken(name, category.isExpense, except: category)) {
      return false;
    }
    final old = category.name;
    if (old != name) {
      await _moveCategoryReferences(old, name, category.isExpense);
      final budgets = Map<String, double>.of(categoryBudgets);
      if (category.isExpense && budgets.containsKey(old)) {
        final limit = budgets.remove(old)!;
        budgets[name] = limit;
        await _settings.put('categoryBudgets', budgets);
      }
    }
    category.name = name;
    await category.save();
    loadCategories();
    loadTransactions();
    loadRecurring();
    return true;
  }

  /// Items that used this category move to "Other". "Other" itself cannot be
  /// deleted (returns false).
  Future<bool> deleteCategory(CategoryItem category) async {
    const fallback = 'Other';
    if (category.name == fallback) return false;
    if (!_categoryNameTaken(fallback, category.isExpense)) {
      await _catBox.add(
        CategoryItem(
          id: newId(),
          name: fallback,
          isExpense: category.isExpense,
        ),
      );
    }
    await _moveCategoryReferences(category.name, fallback, category.isExpense);
    if (category.isExpense) {
      final budgets = Map<String, double>.of(categoryBudgets);
      if (budgets.remove(category.name) != null) {
        await _settings.put('categoryBudgets', budgets);
      }
    }
    await category.delete();
    loadCategories();
    loadTransactions();
    loadRecurring();
    return true;
  }

  Future<void> _moveCategoryReferences(
    String from,
    String to,
    bool isExpense,
  ) async {
    final changed = <dynamic, Transaction>{};
    for (final tx in _txBox.values) {
      if (tx.category == from && tx.isExpense == isExpense && !tx.isTransfer) {
        tx.category = to;
        changed[tx.key] = tx;
      }
    }
    if (changed.isNotEmpty) await _txBox.putAll(changed);
    for (final item in _recurringBox.values) {
      if (item.category == from && item.isExpense == isExpense) {
        item.category = to;
        await item.save();
      }
    }
  }
}
