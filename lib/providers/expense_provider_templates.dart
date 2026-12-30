part of 'expense_provider.dart';

// Favourite entries (templates).
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderTemplates on ExpenseProvider {
  List<TemplateItem> get templates => _templates;

  void loadTemplates() {
    _templates = _templateBox.values.toList()
      ..sort((a, b) {
        final byUse = b.uses.compareTo(a.uses);
        return byUse != 0 ? byUse : a.title.compareTo(b.title);
      });
    _notify();
  }

  Future<void> addTemplate(TemplateItem template) async {
    template.title = template.title.trim();
    template.amount = roundMoney(template.amount);
    if (template.title.isEmpty) return;
    await _templateBox.add(template);
    loadTemplates();
  }

  /// Saves a transaction as a template (does nothing if an identical one exists).
  /// True when a template with the same title, type, category, wallet and
  /// amount is already saved (the Add screen fills its star from this).
  bool hasTemplateLike(Transaction tx) => _templates.any(
    (t) =>
        t.title.toLowerCase() == tx.title.trim().toLowerCase() &&
        t.category == tx.category &&
        t.paymentMethod == tx.paymentMethod &&
        t.isExpense == tx.isExpense &&
        t.amount == roundMoney(tx.amount),
  );

  Future<bool> saveAsTemplate(Transaction tx) async {
    if (hasTemplateLike(tx)) return false;
    await addTemplate(
      TemplateItem(
        id: newId(),
        title: tx.title,
        amount: tx.amount,
        isExpense: tx.isExpense,
        category: tx.category,
        paymentMethod: tx.paymentMethod,
      ),
    );
    return true;
  }

  Future<void> updateTemplate(
    TemplateItem template, {
    required String title,
    required double amount,
  }) async {
    final name = title.trim();
    if (name.isEmpty) return;
    template.title = name;
    template.amount = roundMoney(amount);
    await template.save();
    loadTemplates();
  }

  Future<void> deleteTemplate(TemplateItem template) async {
    await template.delete();
    loadTemplates();
  }

  /// One-tap add. A template with amount 0 needs an [amount].
  Future<bool> useTemplate(
    TemplateItem template, {
    double? amount,
    DateTime? date,
  }) async {
    final value = roundMoney(amount ?? template.amount);
    if (value <= 0) return false;
    await addTransaction(
      Transaction(
        id: newId(),
        title: template.title,
        amount: value,
        date: date ?? DateTime.now(),
        isExpense: template.isExpense,
        category: template.category,
        paymentMethod: template.paymentMethod,
      ),
    );
    template.uses++;
    await template.save();
    loadTemplates();
    return true;
  }
}
