part of 'expense_provider.dart';

// Debts: lending and borrowing, part payments, who owes what, reminders.
// This is a part of ExpenseProvider (same library), split out so the main file
// stays readable. The fields (_debts, _payments) stay in the class because an
// extension can not hold state. Rules: debt rows never count as income or
// expense (see "Money rules" in the README).
extension ExpenseProviderDebts on ExpenseProvider {
  List<DebtItem> get activeDebts => _debts.where((d) => !d.isSettled).toList();
  List<DebtItem> get settledDebts => _debts.where((d) => d.isSettled).toList();

  /// Repayments of one debt, oldest first.
  List<DebtPayment> debtPayments(String debtId) => [
    for (final p in _payments)
      if (p.debtId == debtId) p,
  ]..sort((a, b) => a.date.compareTo(b.date));

  /// Call after changing [_payments] without a notifyListeners() in between.
  void _invalidateDebtMemo() {
    _memoCache.remove('paid');
    _memoCache.remove('people');
    _memoCache.remove('legacy');
  }

  Map<String, double> get _paidByDebt => _memo<Map<String, double>>('paid', () {
    final map = <String, double>{};
    for (final p in _payments) {
      map[p.debtId] = (map[p.debtId] ?? 0) + p.amount;
    }
    return map;
  });

  /// Money already paid back. Debts settled before partial payments existed
  /// count as fully paid.
  double paidOf(DebtItem d) {
    final paid = _paidByDebt[d.id];
    if (paid != null) return roundMoney(paid);
    // Settled in one step by an older version: a `settle_<id>` entry exists.
    if (d.isSettled && _legacySettled.contains(d.id)) return d.amount;
    return 0.0;
  }

  Set<String> get _legacySettled => _memo<Set<String>>('legacy', () {
    final ids = <String>{};
    for (final tx in _transactions) {
      if (tx.id.startsWith('settle_')) ids.add(tx.id.substring(7));
    }
    return ids;
  });

  double remainingOf(DebtItem d) => DebtMath.remaining(d.amount, paidOf(d));

  double _debtSum(
    Iterable<DebtItem> debts,
    bool owedToMe, {
    required bool openAmount,
  }) => sumMoney(
    debts
        .where((d) => d.isOwedToMe == owedToMe)
        .map((d) => openAmount ? remainingOf(d) : d.amount),
  );

  // Active totals are what is still open (after partial payments).
  double get activeOwedToMe => _debtSum(activeDebts, true, openAmount: true);
  double get activeIOwe => _debtSum(activeDebts, false, openAmount: true);
  double get activeNetDebt => roundMoney(activeOwedToMe - activeIOwe);

  double get settledOwedToMe => _debtSum(settledDebts, true, openAmount: false);
  double get settledIOwe => _debtSum(settledDebts, false, openAmount: false);
  double get settledNetDebt => roundMoney(settledOwedToMe - settledIOwe);

  void loadDebts() {
    _debts = _debtBox.values.toList();
    _debts.sort((a, b) => b.date.compareTo(a.date));
    _payments = _paymentBox.values.toList();
    _notify();
  }

  /// Open debts grouped by person (largest first).
  List<PersonDebtSummary> get debtsByPerson =>
      _memo<List<PersonDebtSummary>>('people', () {
        final groups = <String, List<DebtItem>>{};
        for (final d in _debts) {
          if (d.isSettled) continue;
          groups.putIfAbsent(DebtMath.personKey(d.personName), () => []).add(d);
        }
        final result = <PersonDebtSummary>[];
        groups.forEach((key, list) {
          var owed = 0.0;
          var iOwe = 0.0;
          DateTime? nextDue;
          for (final d in list) {
            if (d.isOwedToMe) {
              owed += remainingOf(d);
            } else {
              iOwe += remainingOf(d);
            }
            final due = d.dueDate;
            if (due != null && (nextDue == null || due.isBefore(nextDue))) {
              nextDue = due;
            }
          }
          result.add(
            PersonDebtSummary(
              key,
              list.first.personName,
              roundMoney(owed),
              roundMoney(iOwe),
              nextDue,
              list,
            ),
          );
        });
        result.sort(
          (a, b) => (b.owedToMe + b.iOwe).compareTo(a.owedToMe + a.iOwe),
        );
        return result;
      });

  /// Names used before, most recent first (for suggestions).
  List<String> get knownPeople {
    final seen = <String>{};
    final names = <String>[];
    for (final d in _debts) {
      if (seen.add(DebtMath.personKey(d.personName))) names.add(d.personName);
    }
    return names;
  }

  // Titles are stored in English; displayTitle() translates them.
  String _debtTitle(DebtItem d) => d.isOwedToMe
      ? 'Lent to ${d.personName}'
      : 'Borrowed from ${d.personName}';
  String _settleTitle(DebtItem d) => d.isOwedToMe
      ? '${d.personName} paid me back'
      : 'I paid back ${d.personName}';

  Future<void> addDebt(DebtItem debt) async {
    debt.amount = roundMoney(debt.amount);
    await _debtBox.add(debt);
    await addTransaction(
      Transaction(
        id: 'debt_${debt.id}',
        title: _debtTitle(debt),
        amount: debt.amount,
        date: debt.date,
        isExpense: debt.isOwedToMe, // money leaves (lent) / arrives (borrowed)
        category: 'Other',
        paymentMethod: debt.paymentMethod,
        // Lending / borrowing moves money between you and another person.
        // It changes the wallet but is not income or expense.
        isTransfer: true,
      ),
    );
    loadDebts();
    await _syncDebtReminder(debt);
  }

  Future<void> updateDebt(
    DebtItem debt,
    String newName,
    double newAmount,
    bool newIsOwedToMe,
    DateTime newDate,
    String newPaymentMethod,
    DateTime? newSettledDate, {
    DateTime? dueDate,
    bool clearDueDate = false,
    String? note,
  }) async {
    final paid = paidOf(debt);
    debt.personName = newName;
    // The amount can never drop below what was already paid back.
    debt.amount = roundMoney(newAmount < paid ? paid : newAmount);
    debt.isOwedToMe = newIsOwedToMe;
    debt.date = newDate;
    debt.paymentMethod = newPaymentMethod;
    if (clearDueDate) {
      debt.dueDate = null;
    } else if (dueDate != null) {
      debt.dueDate = dueDate;
    }
    if (note != null) debt.note = note.trim();
    if (newSettledDate != null) debt.settledDate = newSettledDate;
    await debt.save();

    final linked = _txById('debt_${debt.id}');
    if (linked != null) {
      linked.title = _debtTitle(debt);
      linked.amount = debt.amount;
      linked.date = debt.date;
      linked.isExpense = debt.isOwedToMe;
      linked.paymentMethod = debt.paymentMethod;
      await linked.save();
    }

    // Debts settled in one go before partial payments existed.
    final settled = _txById('settle_${debt.id}');
    if (settled != null) {
      settled.title = _settleTitle(debt);
      settled.amount = debt.amount;
      if (newSettledDate != null) settled.date = newSettledDate;
      settled.isExpense = !debt.isOwedToMe;
      settled.paymentMethod = debt.paymentMethod;
      await settled.save();
    }

    for (final payment in debtPayments(debt.id)) {
      final tx = _txById('dpay_${payment.id}');
      if (tx != null) {
        tx.title = _settleTitle(debt);
        tx.isExpense = !debt.isOwedToMe;
        await tx.save();
      }
    }

    await _refreshSettled(debt);
    loadDebts();
    loadTransactions();
    await _syncDebtReminder(debt);
  }

  /// Keeps `isSettled` / `settledDate` in line with the payments.
  Future<void> _refreshSettled(DebtItem d) async {
    final settled = remainingOf(d) <= 0;
    if (settled && !d.isSettled) {
      d.isSettled = true;
      final mine = debtPayments(d.id);
      d.settledDate = mine.isEmpty ? DateTime.now() : mine.last.date;
    } else if (!settled && d.isSettled) {
      d.isSettled = false;
      d.settledDate = null;
    }
    await d.save();
  }

  /// Records a (partial) repayment. The amount is capped at what is still
  /// open. Returns false when there is nothing to pay.
  Future<bool> addPayment(
    DebtItem debt,
    double amount, {
    DateTime? date,
    String? wallet,
  }) async {
    final left = remainingOf(debt);
    var value = roundMoney(amount);
    if (value <= 0 || left <= 0) return false;
    if (value > left) value = left;
    final when = date ?? DateTime.now();
    final payment = DebtPayment(
      id: newId(),
      debtId: debt.id,
      amount: value,
      date: when,
      paymentMethod: wallet ?? debt.paymentMethod,
    );
    await _paymentBox.add(payment);
    _payments.add(payment);
    _invalidateDebtMemo();
    await addTransaction(
      Transaction(
        id: 'dpay_${payment.id}',
        title: _settleTitle(debt),
        amount: value,
        date: when,
        isExpense: !debt.isOwedToMe, // the opposite of the original
        category: 'Other',
        paymentMethod: payment.paymentMethod,
        isTransfer: true, // paying a debt back is not an expense
      ),
    );
    await _refreshSettled(debt);
    loadDebts();
    await _syncDebtReminder(debt);
    return true;
  }

  /// Pays everything that is still open.
  Future<void> settleDebt(DebtItem debt) async {
    final left = remainingOf(debt);
    if (left > 0) {
      await addPayment(debt, left);
    } else {
      debt.isSettled = true;
      debt.settledDate ??= DateTime.now();
      await debt.save();
      loadDebts();
      await _syncDebtReminder(debt);
    }
  }

  Future<void> deletePayment(DebtPayment payment) async {
    DebtItem? debt;
    for (final d in _debts) {
      if (d.id == payment.debtId) debt = d;
    }
    await _deleteTxById('dpay_${payment.id}');
    _payments.removeWhere((p) => p.id == payment.id);
    _invalidateDebtMemo();
    await payment.delete();
    if (debt != null) {
      await _refreshSettled(debt);
      await _syncDebtReminder(debt);
    }
    loadDebts();
    loadTransactions();
  }

  Future<void> _removeAllPayments(DebtItem debt) async {
    for (final payment in debtPayments(debt.id)) {
      await _deleteTxById('dpay_${payment.id}');
      await payment.delete();
    }
    _payments.removeWhere((p) => p.debtId == debt.id);
    _invalidateDebtMemo();
    await _deleteTxById('settle_${debt.id}'); // legacy one-step settle
  }

  Future<void> unsettleDebt(DebtItem debt) async {
    await _removeAllPayments(debt);
    debt.isSettled = false;
    debt.settledDate = null;
    await debt.save();
    loadDebts();
    loadTransactions();
    await _syncDebtReminder(debt);
  }

  Future<void> deleteDebt(DebtItem debt) async {
    final debtId = debt.id;
    await _removeAllPayments(debt);
    final reminderId = notificationIdFor('debt:$debtId');
    await debt.delete();
    await _deleteTxById('debt_$debtId');
    loadDebts();
    loadTransactions();
    await debtReminderScheduler?.call(reminderId, null, '', '');
  }

  /// Pays every open debt with one person (oldest first). Returns how many.
  Future<int> settleAllWith(String personKey) async {
    final open =
        activeDebts
            .where((d) => DebtMath.personKey(d.personName) == personKey)
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    var count = 0;
    for (final d in open) {
      if (await addPayment(d, remainingOf(d))) count++;
    }
    return count;
  }

  // ----- Split a bill with friends -----
  /// I paid [total] from [wallet]. My own share becomes an expense; each
  /// friend's share becomes a debt they owe me. Returns false when the
  /// shares do not fit into the total.
  Future<bool> splitBill({
    required String title,
    required double total,
    required String wallet,
    required String category,
    required DateTime date,
    required List<SplitShare> friends,
    DateTime? dueDate,
  }) async {
    final bill = roundMoney(total);
    final shares = [
      for (final f in friends)
        if (f.name.trim().isNotEmpty && f.amount > 0) f,
    ];
    final mine = SplitMath.myShare(bill, shares.map((f) => f.amount));
    if (bill <= 0 || title.trim().isEmpty || shares.isEmpty || mine < 0) {
      return false;
    }
    if (mine > 0) {
      await addTransaction(
        Transaction(
          id: newId(),
          title: title.trim(),
          amount: mine,
          date: date,
          isExpense: true,
          category: category,
          paymentMethod: wallet,
        ),
      );
    }
    for (final f in shares) {
      await addDebt(
        DebtItem(
          id: newId(),
          personName: f.name.trim(),
          amount: f.amount,
          date: date,
          isOwedToMe: true,
          paymentMethod: wallet,
          dueDate: dueDate,
          note: title.trim(),
        ),
      );
    }
    return true;
  }

  /// A polite message to send to someone who owes me money.
  String reminderMessage(DebtItem debt, String dateText) => tf(
    'Hi {name}, a friendly reminder about {amount} that I lent you on {date}. Could you send it when you can? Thank you!',
    {
      'name': debt.personName,
      'amount': MoneyFormat(_currencySymbol).format(remainingOf(debt)),
      'date': dateText,
    },
  );

  /// Same message, for everything one person owes me in total.
  String personReminderMessage(PersonDebtSummary person, String dateText) => tf(
    'Hi {name}, a friendly reminder about {amount} that I lent you on {date}. Could you send it when you can? Thank you!',
    {
      'name': person.name,
      'amount': MoneyFormat(_currencySymbol).format(person.owedToMe),
      'date': dateText,
    },
  );

  // ----- Due-date reminders -----
  Future<void> _syncDebtReminder(DebtItem d) async {
    final scheduler = debtReminderScheduler;
    if (scheduler == null) return;
    final id = notificationIdFor('debt:${d.id}');
    DateTime? when;
    final due = d.dueDate;
    if (!d.isSettled && due != null) {
      final at = DateTime(due.year, due.month, due.day, 9);
      if (at.isAfter(DateTime.now())) when = at;
    }
    final amount = moneyFormat.format(remainingOf(d));
    final body = d.isOwedToMe
        ? tf('{name} owes you {amount}', {
            'name': d.personName,
            'amount': amount,
          })
        : tf('You owe {name} {amount}', {
            'name': d.personName,
            'amount': amount,
          });
    await scheduler(id, when, t('Debt due'), body);
  }

  /// Re-applies every reminder (call at start-up). Settled debts are cancelled.
  Future<void> syncAllDebtReminders() async {
    for (final d in List<DebtItem>.of(_debts)) {
      await _syncDebtReminder(d);
    }
  }
}
