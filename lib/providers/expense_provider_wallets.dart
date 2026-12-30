part of 'expense_provider.dart';

// Wallets: balances, add / rename / delete.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderWallets on ExpenseProvider {
  List<String> get activeWallets => _wallets.map((w) => w.name).toList();
  List<WalletItem> rawWallets() => _wallets;

  /// Real balance of one wallet up to the end of the selected month.
  double walletBalance(String walletName) {
    final endExclusive = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + 1,
      1,
    );
    return sumMoney(
      _transactions
          .where(
            (tx) =>
                tx.paymentMethod == walletName &&
                tx.date.isBefore(endExclusive),
          )
          .map((tx) => tx.isExpense ? -tx.amount : tx.amount),
    );
  }

  void loadWallets() {
    final box = _walletBox;
    if (box.isEmpty) {
      box.addAll([
        WalletItem(id: '1', name: 'Cash'),
        WalletItem(id: '2', name: 'KBZPay'),
        WalletItem(id: '3', name: 'AYA Pay'),
        WalletItem(id: '4', name: 'CB Pay'),
        WalletItem(id: '5', name: 'Bank Transfer'),
      ]);
    }
    _wallets = box.values.toList();
    _notify();
  }

  bool _walletNameTaken(String name, {WalletItem? except}) => _wallets.any(
    (w) => w != except && w.name.toLowerCase() == name.toLowerCase(),
  );

  /// Returns false when the name is empty or already used.
  Future<bool> addWallet(WalletItem wallet) async {
    wallet.name = wallet.name.trim();
    if (wallet.name.isEmpty || _walletNameTaken(wallet.name)) return false;
    await _walletBox.add(wallet);
    loadWallets();
    return true;
  }

  Future<bool> updateWallet(WalletItem wallet, String newName) async {
    final name = newName.trim();
    if (name.isEmpty || _walletNameTaken(name, except: wallet)) return false;
    await _moveWalletReferences(wallet.name, name);
    wallet.name = name;
    await wallet.save();
    loadWallets();
    loadTransactions();
    loadDebts();
    loadRecurring();
    return true;
  }

  bool canDeleteWallet(WalletItem wallet) => _wallets.length > 1;

  bool canDeleteCategory(CategoryItem category) => category.name != 'Other';

  /// Items that used this wallet move to another wallet. The last wallet
  /// cannot be deleted (returns false).
  Future<bool> deleteWallet(WalletItem wallet) async {
    final others = _wallets.where((w) => w != wallet).toList();
    if (others.isEmpty) return false;
    await _moveWalletReferences(wallet.name, others.first.name);
    await wallet.delete();
    loadWallets();
    loadTransactions();
    loadDebts();
    loadRecurring();
    return true;
  }

  Future<void> _moveWalletReferences(String from, String to) async {
    if (from == to) return;
    // One batched write instead of one disk write per transaction.
    final changed = <dynamic, Transaction>{};
    for (final tx in _txBox.values) {
      if (tx.paymentMethod == from) {
        tx.paymentMethod = to;
        changed[tx.key] = tx;
      }
    }
    if (changed.isNotEmpty) await _txBox.putAll(changed);
    for (final debt in _debtBox.values) {
      if (debt.paymentMethod == from) {
        debt.paymentMethod = to;
        await debt.save();
      }
    }
    for (final item in _recurringBox.values) {
      if (item.paymentMethod == from) {
        item.paymentMethod = to;
        await item.save();
      }
    }
  }
}
