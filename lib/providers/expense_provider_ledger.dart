part of 'expense_provider.dart';

// Wallet transfers, opening balance, balance adjustment, repair of old rows.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderLedger on ExpenseProvider {
  Future<bool> addTransfer({
    required String fromWallet,
    required String toWallet,
    required double amount,
    required DateTime date,
  }) async {
    final value = roundMoney(amount);
    if (fromWallet == toWallet || value <= 0) return false;
    final gid = newId();
    // One SQLite transaction: a half-saved transfer would break the balances.
    await AppDatabase.instance.batch(() async {
      await _txBox.add(
        Transaction(
          id: 'transfer_out_$gid',
          title: 'Transfer to $toWallet',
          amount: value,
          date: date,
          isExpense: true,
          category: 'Transfer',
          paymentMethod: fromWallet,
          isTransfer: true,
        ),
      );
      await _txBox.add(
        Transaction(
          id: 'transfer_in_$gid',
          title: 'Transfer from $fromWallet',
          amount: value,
          date: date,
          isExpense: false,
          category: 'Transfer',
          paymentMethod: toWallet,
          isTransfer: true,
        ),
      );
    });
    loadTransactions();
    return true;
  }

  /// Older versions saved lent / borrowed / paid-back rows as normal income
  /// and expense, which inflated every report. Marks them once so they only
  /// move wallet balances. Safe to run again (rows already marked are skipped).
  Future<void> repairDebtRows() async {
    final changed = <dynamic, Transaction>{};
    for (final tx in _txBox.values) {
      if (tx.isTransfer) continue;
      final id = tx.id;
      if (id.startsWith('debt_') ||
          id.startsWith('dpay_') ||
          id.startsWith('settle_')) {
        tx.isTransfer = true;
        changed[tx.key] = tx;
      }
    }
    if (changed.isEmpty) return;
    await _txBox.putAll(changed);
    loadTransactions();
  }

  /// Real balance of a wallet today (all entries, not just up to a month).
  double walletBalanceNow(String walletName) => sumMoney(
    _transactions
        .where((tx) => tx.paymentMethod == walletName)
        .map((tx) => tx.isExpense ? -tx.amount : tx.amount),
  );

  /// Money a wallet already held before the app was used. It is dated before
  /// everything else, so it counts as money carried over, not as income.
  /// Calling it again changes the same entry instead of adding a second one.
  Future<void> setOpeningBalance(WalletItem wallet, double amount) async {
    final value = roundMoney(amount);
    final id = 'opening_${wallet.id}';
    final existing = _txById(id);
    if (value == 0) {
      if (existing != null) {
        await existing.delete();
        loadTransactions();
      }
      return;
    }
    var first = budgetStartDate;
    for (final tx in _transactions) {
      if (tx.date.isBefore(first)) first = tx.date;
    }
    final date = DateTime(first.year, first.month, first.day - 1);
    if (existing != null) {
      existing.amount = value.abs();
      existing.isExpense = value < 0;
      existing.date = date;
      existing.paymentMethod = wallet.name;
      await existing.save();
      loadTransactions();
      return;
    }
    await addTransaction(
      Transaction(
        id: id,
        title: 'Opening balance',
        amount: value.abs(),
        date: date,
        isExpense: value < 0,
        category: 'Transfer',
        paymentMethod: wallet.name,
        isTransfer: true,
      ),
    );
  }

  /// Makes the app match the real money: records the difference as a
  /// "Balance adjustment" (income if the wallet holds more than the app
  /// thought, expense if less). Returns the difference (0 = already equal).
  Future<double> adjustWalletBalance(WalletItem wallet, double actual) async {
    final diff = roundMoney(roundMoney(actual) - walletBalanceNow(wallet.name));
    if (diff == 0) return 0;
    await addTransaction(
      Transaction(
        id: 'adjust_${newId()}',
        title: 'Balance adjustment',
        amount: diff.abs(),
        date: DateTime.now(),
        isExpense: diff < 0,
        category: 'Other',
        paymentMethod: wallet.name,
      ),
    );
    return diff;
  }

  /// Title shown in lists. Debt / transfer titles are stored in English and
  /// translated here, so switching language also updates old entries.
  String displayTitle(Transaction tx) {
    if (!_isBurmese) return tx.title;
    final title = tx.title;
    if (title.startsWith('Lent to ')) {
      return '${t('Lent to')} ${title.substring('Lent to '.length)}';
    }
    if (title.startsWith('Borrowed from ')) {
      return '${t('Borrowed from')} ${title.substring('Borrowed from '.length)}';
    }
    if (title.startsWith('Transfer to ')) {
      return '${t('Transfer to')} ${title.substring('Transfer to '.length)}';
    }
    if (title.startsWith('Transfer from ')) {
      return '${t('Transfer from')} ${title.substring('Transfer from '.length)}';
    }
    if (title.endsWith(' paid me back')) {
      final name = title.substring(0, title.length - ' paid me back'.length);
      return '$name ပြန်ဆပ်ပြီးပါပြီ';
    }
    if (title.startsWith('I paid back ')) {
      return '${title.substring('I paid back '.length)} ကို ပြန်ဆပ်ခဲ့သည်';
    }
    if (title == 'Opening balance' || title == 'Balance adjustment') {
      return t(title);
    }
    return title;
  }
}
