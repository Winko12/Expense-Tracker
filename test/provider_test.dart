// Integration tests for ExpenseProvider with a real (temporary) SQLite database.
// Run with: flutter test
import 'dart:io';

import 'package:expense_tracker/data/app_database.dart';
import 'package:expense_tracker/logic/report_math.dart';
import 'package:expense_tracker/logic/split_math.dart';
import 'package:expense_tracker/logic/tx_filter.dart';
import 'package:expense_tracker/models/debt_item.dart';
import 'package:expense_tracker/models/goal_item.dart';
import 'package:expense_tracker/models/recurring_item.dart';
import 'package:expense_tracker/models/stats_filter.dart';
import 'package:expense_tracker/models/template_item.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:expense_tracker/models/wallet_item.dart';
import 'package:expense_tracker/providers/expense_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_db.dart';

Transaction _tx(
  String id,
  double amount, {
  bool isExpense = true,
  String category = 'Food',
  String wallet = 'Cash',
  DateTime? date,
}) => Transaction(
  id: id,
  title: 'Test $id',
  amount: amount,
  date: date ?? DateTime.now(),
  isExpense: isExpense,
  category: category,
  paymentMethod: wallet,
);

ExpenseProvider _newProvider() => ExpenseProvider()
  ..loadCategories()
  ..loadWallets()
  ..loadTransactions()
  ..loadDebts()
  ..loadRecurring()
  ..loadGoals()
  ..loadTemplates();

void main() {
  late Directory dir;
  late String dbPath;
  late AppDatabase store;
  late ExpenseProvider p;

  /// Closes the database file and opens it again (like restarting the app).
  Future<void> restartApp() async {
    await store.close();
    store = await openTestDatabase(dbPath);
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('expense_tracker_test');
    dbPath = '${dir.path}/test.db';
    store = await openTestDatabase(dbPath);
    p = _newProvider();
  });

  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });

  test(
    'a transfer moves wallet balances but is not income or expense',
    () async {
      await p.addTransaction(
        _tx('a', 1000, isExpense: false, category: 'Salary'),
      );
      await p.addTransfer(
        fromWallet: 'Cash',
        toWallet: 'KBZPay',
        amount: 400,
        date: DateTime.now(),
      );
      expect(p.monthlyIncome, 1000);
      expect(p.monthlyExpense, 0);
      expect(p.walletBalance('Cash'), 600);
      expect(p.walletBalance('KBZPay'), 400);
      expect(p.totalBalance, 1000);
    },
  );

  test(
    'deleting one side of a transfer removes both; undo restores both',
    () async {
      await p.addTransfer(
        fromWallet: 'Cash',
        toWallet: 'KBZPay',
        amount: 50,
        date: DateTime.now(),
      );
      expect(p.transactions.length, 2);
      final removed = await p.deleteTransaction(p.transactions.first);
      expect(removed.length, 2);
      expect(p.transactions, isEmpty);
      await p.restoreTransactions(removed);
      expect(p.transactions.length, 2);
    },
  );

  test('renaming a category updates transactions and its limit', () async {
    await p.addTransaction(_tx('a', 10, category: 'Food'));
    p.setCategoryBudget('Food', 5000);
    final food = p.rawCategories.firstWhere((c) => c.name == 'Food');
    expect(await p.updateCategory(food, 'Meals'), isTrue);
    expect(p.transactions.single.category, 'Meals');
    expect(p.categoryBudgets['Meals'], 5000);
    expect(p.categoryBudgets.containsKey('Food'), isFalse);
  });

  test('deleting a category moves its transactions to Other', () async {
    await p.addTransaction(_tx('a', 10, category: 'Shopping'));
    final shopping = p.rawCategories.firstWhere((c) => c.name == 'Shopping');
    expect(await p.deleteCategory(shopping), isTrue);
    expect(p.transactions.single.category, 'Other');
    final other = p.rawCategories.firstWhere(
      (c) => c.name == 'Other' && c.isExpense,
    );
    expect(p.canDeleteCategory(other), isFalse);
  });

  test(
    'duplicate names are refused and the last wallet cannot be deleted',
    () async {
      expect(
        await p.addWallet(WalletItem(id: 'x', name: 'cash')), // same as "Cash"
        isFalse,
      );
      while (p.rawWallets().length > 1) {
        expect(await p.deleteWallet(p.rawWallets().first), isTrue);
      }
      expect(p.canDeleteWallet(p.rawWallets().first), isFalse);
      expect(await p.deleteWallet(p.rawWallets().first), isFalse);
    },
  );

  test('deleting a wallet moves its transactions to another wallet', () async {
    await p.addTransaction(_tx('a', 10, wallet: 'KBZPay'));
    final kbz = p.rawWallets().firstWhere((w) => w.name == 'KBZPay');
    await p.deleteWallet(kbz);
    expect(p.transactions.single.paymentMethod, isNot('KBZPay'));
  });

  test('the budget cycle survives an app restart', () {
    final start = DateTime(2026, 3, 5);
    p.updateBudgetCycle(startDate: start, durationDays: 20);
    final restarted = _newProvider();
    expect(restarted.budgetStartDate, start);
    expect(restarted.budgetDuration, 20);
  });

  test('daily limit is 0 (not Infinity) after the cycle ended', () async {
    final start = DateTime.now().subtract(const Duration(days: 40));
    p.updateBudgetCycle(startDate: start, durationDays: 10);
    await p.addTransaction(
      _tx('a', 1000, isExpense: false, category: 'Salary', date: start),
    );
    expect(p.effectiveRemainingDays, 0);
    expect(p.safeDailyLimit, 0);
    expect(p.safeDailyLimit.isFinite, isTrue);
  });

  test('recurring transactions are generated once, never twice', () async {
    final now = DateTime.now();
    await p.addRecurring(
      RecurringItem(
        id: 'r1',
        title: 'Rent',
        amount: 100,
        isExpense: true,
        category: 'Bills',
        paymentMethod: 'Cash',
        frequency: 1,
        startDate: DateTime(now.year, now.month - 3, 1),
      ),
    );
    final first = p.transactions.length;
    expect(first, greaterThanOrEqualTo(3));
    expect(await p.applyRecurring(), 0);
    expect(p.transactions.length, first);
    expect(p.transactions.map((t) => t.id).toSet().length, first);
  });

  test(
    'clearAllData removes transactions and debts but keeps categories',
    () async {
      await p.addTransaction(_tx('a', 10));
      await p.addDebt(
        DebtItem(
          id: 'd1',
          personName: 'Aung',
          amount: 100,
          date: DateTime.now(),
          isOwedToMe: true,
          paymentMethod: 'Cash',
        ),
      );
      expect(p.transactions.length, 2); // the expense + the debt's own entry
      await p.clearAllData();
      expect(p.transactions, isEmpty);
      expect(p.activeDebts, isEmpty);
      expect(p.expenseCategories, isNotEmpty);
    },
  );

  test('note and receipt path survive a database round trip', () async {
    final tx = _tx('n', 5)
      ..note = 'with milk'
      ..receiptPath = '/tmp/r.jpg';
    await p.addTransaction(tx);
    await restartApp();
    final reloaded = _newProvider().transactions.single;
    expect(reloaded.note, 'with milk');
    expect(reloaded.receiptPath, '/tmp/r.jpg');
    p.search('milk');
    expect(p.filteredTransactions.length, 1);
  });

  test('budget alert fires at 80% and at the limit, once each', () async {
    final alerts = <String>[];
    p.alertNotifier = (title, body) async => alerts.add(body);
    p.setCategoryBudget('Food', 1000);
    await p.addTransaction(_tx('a', 500, category: 'Food'));
    expect(alerts, isEmpty);
    await p.addTransaction(_tx('b', 350, category: 'Food')); // 850 -> 80%
    expect(alerts.length, 1);
    await p.addTransaction(_tx('c', 50, category: 'Food')); // 900 -> nothing
    expect(alerts.length, 1);
    await p.addTransaction(_tx('d', 100, category: 'Food')); // 1000 -> limit
    expect(alerts.length, 2);
    await p.addTransaction(_tx('e', 10, category: 'Shopping')); // no limit
    expect(alerts.length, 2);
  });

  test('wallet history ends with the current balance', () async {
    await p.addTransaction(_tx('a', 300, isExpense: false, category: 'Salary'));
    await p.addTransaction(_tx('b', 100, wallet: 'Cash'));
    final history = p.walletBalanceHistory('Cash', months: 3);
    expect(history.length, 3);
    expect(history.last.value, 200);
    expect(history.first.value, 0);
  });

  test('savings goals: add, withdraw, never below zero', () async {
    await p.addGoal(GoalItem(id: 'g', name: 'Phone', targetAmount: 1000));
    final goal = p.goals.single;
    await p.changeGoalSaved(goal, 400);
    expect(goal.savedAmount, 400);
    await p.changeGoalSaved(goal, -900);
    expect(goal.savedAmount, 0);
    await p.addGoal(GoalItem(id: 'x', name: '  ', targetAmount: 50));
    expect(p.goals.length, 1); // empty name ignored
    await p.clearAllData();
    expect(p.goals, isEmpty);
  });

  test('first-run tour is skipped for people who already have data', () async {
    expect(p.onboardingDone, isFalse); // empty database -> show the tour
    p.completeOnboarding();
    expect(_newProvider().onboardingDone, isTrue);
    await store.settings.clear();
    await p.addTransaction(_tx('a', 1));
    expect(_newProvider().onboardingDone, isTrue);
  });

  test(
    'suggestions learn from history and ignore removed categories',
    () async {
      await p.addTransaction(
        _tx('a', 1500, category: 'Food', wallet: 'KBZPay'),
      );
      final tx = p.transactions.single..title = 'Coffee';
      await p.updateTransaction(tx);
      final s = p.suggestFor('coff')!;
      expect(s.category, 'Food');
      expect(s.wallet, 'KBZPay');
      expect(s.lastAmount, 1500);
      final food = p.rawCategories.firstWhere((c) => c.name == 'Food');
      await p.deleteCategory(food); // history is moved to "Other"
      expect(p.suggestFor('coffee')!.category, 'Other');
      expect(p.suggestFor('nothing like it'), isNull);
    },
  );

  test('templates: one tap add, amount 0 asks, most used first', () async {
    await p.addTemplate(
      TemplateItem(
        id: 't1',
        title: 'Coffee',
        amount: 1500,
        isExpense: true,
        category: 'Food',
        paymentMethod: 'Cash',
      ),
    );
    await p.addTemplate(
      TemplateItem(
        id: 't2',
        title: 'Taxi',
        amount: 0,
        isExpense: true,
        category: 'Transport',
        paymentMethod: 'Cash',
      ),
    );
    expect(
      await p.useTemplate(p.templates.firstWhere((t) => t.id == 't2')),
      isFalse,
    );
    expect(
      await p.useTemplate(
        p.templates.firstWhere((t) => t.id == 't2'),
        amount: 4000,
      ),
      isTrue,
    );
    expect(p.templates.first.id, 't2'); // used once, so it moves up
    expect(p.transactions.single.amount, 4000);
    final tx = p.transactions.single;
    expect(await p.saveAsTemplate(tx), isTrue);
    expect(await p.saveAsTemplate(tx), isFalse); // duplicate
  });

  test('advanced filter narrows the list and the totals', () async {
    await p.addTransaction(_tx('a', 500, category: 'Food', wallet: 'Cash'));
    await p.addTransaction(
      _tx('b', 9000, category: 'Shopping', wallet: 'KBZPay'),
    );
    await p.addTransaction(_tx('c', 700, isExpense: false, category: 'Salary'));
    p.setTxFilter(const TxFilter(type: TxType.expense, minAmount: 1000));
    expect(p.filteredTransactions.length, 1);
    expect(p.monthlyExpense, 9000);
    expect(p.isFiltering, isTrue);
    p.setTxFilter(const TxFilter(wallets: {'Cash'}));
    expect(p.filteredTransactions.length, 2); // Food + Salary (default wallet)
    p.clearTxFilter();
    expect(p.filteredTransactions.length, 3);
    expect(p.isFiltering, isFalse);
  });

  test('a date range in the filter replaces the month', () async {
    final old = DateTime(2025, 1, 15);
    await p.addTransaction(_tx('a', 10, date: old));
    expect(p.filteredTransactions, isEmpty); // current month only
    p.setTxFilter(
      TxFilter(from: DateTime(2025, 1, 1), to: DateTime(2025, 1, 31)),
    );
    expect(p.filteredTransactions.length, 1);
  });

  test('envelope: unused money carries over, switch is saved', () async {
    p.updateBudgetCycle(startDate: DateTime(2026, 3, 1), durationDays: 30);
    p.setCategoryBudget('Food', 1000);
    // previous cycles (30 days each, newest first): Feb 1-Mar 2 -> spent 300,
    // Jan 2-Jan 31 -> spent 800
    await p.addTransaction(
      _tx('a', 300, category: 'Food', date: DateTime(2026, 2, 10)),
    );
    await p.addTransaction(
      _tx('b', 800, category: 'Food', date: DateTime(2026, 1, 10)),
    );
    expect(p.categoryCarry('Food'), 0); // switch is off
    p.setCategoryRollover('Food', true);
    // oldest first: carry = 1000-800 = 200, then 200+1000-300 = 900
    expect(p.categoryCarry('Food'), 900);
    expect(p.categoryAvailable('Food'), 1900);
    expect(_newProvider().isRollover('Food'), isTrue);
  });

  test('envelope totals: allocated and unallocated', () async {
    p.updateBudgetCycle(
      startDate: DateTime.now().subtract(const Duration(days: 1)),
      durationDays: 30,
    );
    await p.addTransaction(
      _tx('a', 10000, isExpense: false, category: 'Salary'),
    );
    p.setCategoryBudget('Food', 3000);
    p.setCategoryBudget('Bills', 2000);
    expect(p.totalAllocated, 5000);
    expect(p.unallocated, p.spendableIncome - 5000);
  });

  test('privacy, screenshot block and auto-lock are saved', () async {
    final applied = <bool>[];
    p.screenSecureApplier = (v) async => applied.add(v);
    p.setPrivacyMode(true);
    await p.setScreenSecure(true);
    p.setAutoLockSeconds(300);
    expect(applied, [true]);
    final again = _newProvider();
    expect(again.privacyMode, isTrue);
    expect(again.screenSecure, isTrue);
    expect(again.autoLockSeconds, 300);
    expect(again.moneyFormat.format(12345), 'Ks •••• '.trim());
  });

  test('net worth = wallets + lent - borrowed', () async {
    await p.addTransaction(
      _tx('a', 1000, isExpense: false, category: 'Salary'),
    );
    await p.addDebt(
      DebtItem(
        id: 'd',
        personName: 'Aung',
        amount: 200,
        date: DateTime.now(),
        isOwedToMe: true,
        paymentMethod: 'Cash',
      ),
    );
    expect(p.totalBalance, 800);
    expect(p.netWorth, 1000);
  });

  DebtItem debt(
    String id,
    double amount, {
    bool owedToMe = true,
    String name = 'Aung',
    DateTime? due,
  }) => DebtItem(
    id: id,
    personName: name,
    amount: amount,
    date: DateTime.now(),
    isOwedToMe: owedToMe,
    paymentMethod: 'Cash',
    dueDate: due,
  );

  test(
    'debt: partial payments reduce what is open and settle at zero',
    () async {
      await p.addDebt(debt('d1', 1000));
      final d = p.activeDebts.single;
      expect(p.activeOwedToMe, 1000);
      expect(await p.addPayment(d, 400), isTrue);
      expect(p.remainingOf(d), 600);
      expect(p.activeOwedToMe, 600);
      expect(d.isSettled, isFalse);
      expect(p.debtPayments('d1').length, 1);
      // the repayment is real money coming back into the wallet
      expect(p.walletBalance('Cash'), -1000 + 400);
      expect(await p.addPayment(d, 5000), isTrue); // capped at the open 600
      expect(p.remainingOf(d), 0);
      expect(d.isSettled, isTrue);
      expect(d.settledDate, isNotNull);
      expect(p.activeDebts, isEmpty);
      expect(p.settledOwedToMe, 1000);
      expect(p.walletBalance('Cash'), 0);
      expect(await p.addPayment(d, 1), isFalse); // nothing left to pay
    },
  );

  test('debt: deleting a payment re-opens the debt', () async {
    await p.addDebt(debt('d1', 500));
    final d = p.activeDebts.single;
    await p.settleDebt(d);
    expect(d.isSettled, isTrue);
    await p.deletePayment(p.debtPayments('d1').single);
    expect(d.isSettled, isFalse);
    expect(d.settledDate, isNull);
    expect(p.remainingOf(d), 500);
    expect(p.walletBalance('Cash'), -500);
  });

  test('debt: unsettle and delete remove every ledger entry', () async {
    await p.addDebt(debt('d1', 500));
    final d = p.activeDebts.single;
    await p.addPayment(d, 200);
    await p.addPayment(d, 300);
    expect(p.transactions.length, 3);
    await p.unsettleDebt(d);
    expect(p.transactions.length, 1);
    expect(p.debtPayments('d1'), isEmpty);
    expect(d.isSettled, isFalse);
    await p.deleteDebt(d);
    expect(p.transactions, isEmpty);
    expect(p.activeDebts, isEmpty);
  });

  test('debt: borrowed money works the other way round', () async {
    await p.addDebt(debt('b1', 800, owedToMe: false, name: 'Mya'));
    final d = p.activeDebts.single;
    expect(p.activeIOwe, 800);
    expect(p.walletBalance('Cash'), 800); // borrowing is income
    await p.addPayment(d, 300);
    expect(p.activeIOwe, 500);
    expect(p.walletBalance('Cash'), 500);
    expect(p.displayTitle(p.transactions.first).isNotEmpty, isTrue);
  });

  test('debt: due date and note survive a restart (adapter fix)', () async {
    final due = DateTime(2030, 1, 5);
    await p.addDebt(debt('d1', 100, due: due)..note = 'Dinner');
    await p.settleDebt(p.activeDebts.single); // sets settledDate
    await restartApp();
    final again = _newProvider().settledDebts.single;
    expect(again.dueDate, due);
    expect(again.note, 'Dinner');
    expect(again.settledDate, isNotNull); // used to be lost on restart
  });

  test('debt: editing cannot drop the amount below what was paid', () async {
    await p.addDebt(debt('d1', 1000));
    final d = p.activeDebts.single;
    await p.addPayment(d, 600);
    await p.updateDebt(d, 'Aung', 100, true, DateTime.now(), 'Cash', null);
    expect(d.amount, 600);
    expect(d.isSettled, isTrue);
  });

  test('debt: people view groups names regardless of case', () async {
    await p.addDebt(debt('d1', 100, name: 'Aung'));
    await p.addDebt(debt('d2', 250, name: ' aung '));
    await p.addDebt(debt('d3', 40, name: 'Mya', owedToMe: false));
    final people = p.debtsByPerson;
    expect(people.length, 2);
    expect(people.first.owedToMe, 350);
    expect(people.first.debts.length, 2);
    expect(p.knownPeople.length, 2);
    expect(await p.settleAllWith(people.first.key), 2);
    expect(p.debtsByPerson.length, 1);
    expect(p.activeOwedToMe, 0);
  });

  test('split bill: my share is an expense, friends become debts', () async {
    final ok = await p.splitBill(
      title: 'Dinner',
      total: 30000,
      wallet: 'Cash',
      category: 'Food',
      date: DateTime.now(),
      friends: const [SplitShare('Aung', 10000), SplitShare('Mya', 10000)],
      dueDate: DateTime(2030, 1, 1),
    );
    expect(ok, isTrue);
    expect(p.activeOwedToMe, 20000);
    expect(p.activeDebts.length, 2);
    expect(p.activeDebts.first.note, 'Dinner');
    // all 30,000 left the wallet; 10,000 is my real expense, 20,000 is lent
    expect(p.walletBalance('Cash'), -30000);
    final mine = p.transactions.where((t) => t.title == 'Dinner').single;
    expect(mine.amount, 10000);
    expect(
      await p.splitBill(
        title: 'Too much',
        total: 100,
        wallet: 'Cash',
        category: 'Food',
        date: DateTime.now(),
        friends: const [SplitShare('A', 80), SplitShare('B', 80)],
      ),
      isFalse,
    );
    expect(p.activeDebts.length, 2); // nothing was added
  });

  test(
    'debt reminders are scheduled for the due date and cancelled when settled',
    () async {
      final calls = <String>[];
      p.debtReminderScheduler = (id, when, title, body) async =>
          calls.add('${when == null ? 'cancel' : 'set'}|$body');
      final due = DateTime.now().add(const Duration(days: 5));
      await p.addDebt(debt('d1', 1000, due: due));
      expect(calls.last.startsWith('set|'), isTrue);
      expect(calls.last.contains('Aung owes you'), isTrue);
      await p.settleDebt(p.activeDebts.single);
      expect(calls.last.startsWith('cancel|'), isTrue);
      // a due date in the past is never scheduled
      await p.addDebt(debt('d2', 10, due: DateTime(2020, 1, 1)));
      expect(calls.last.startsWith('cancel|'), isTrue);
    },
  );

  test('reminder message and report API', () async {
    await p.addDebt(debt('d1', 1500));
    final msg = p.reminderMessage(p.activeDebts.single, '2026-11-20');
    expect(msg.contains('Aung'), isTrue);
    expect(msg.contains('1,500'), isTrue);
    await p.addTransaction(_tx('x', 700, category: 'Food'));
    final r = p.reportFor(ReportPeriod.month, DateTime.now());
    expect(r.expense, 700); // lending is not an expense
    expect(
      p.reportFor(ReportPeriod.week, DateTime.now()).transactionCount,
      greaterThanOrEqualTo(1),
    );
  });

  test('report reminder is saved; permission refusal keeps it off', () async {
    p.reportReminderScheduler = (mode, title, body) async => mode != 2;
    expect(await p.setReportReminder(1), isTrue);
    expect(p.reportReminder, 1);
    expect(await p.setReportReminder(2), isFalse); // refused
    expect(p.reportReminder, 1);
    expect(_newProvider().reportReminder, 1);
  });

  test('user guide progress is remembered', () async {
    expect(p.guidePage('debts'), 0);
    p.setGuidePage('debts', 3);
    p.markGuideDone('debts');
    final again = _newProvider();
    expect(again.guidePage('debts'), 3);
    expect(again.isGuideDone('debts'), isTrue);
    expect(again.guideDoneCount, 1);
    again.resetGuideProgress();
    expect(again.guideDoneCount, 0);
  });

  test(
    'debt: settled by an older version still counts as fully paid',
    () async {
      await p.addDebt(debt('old', 700));
      final d = p.activeDebts.single;
      d
        ..isSettled = true
        ..settledDate = DateTime.now();
      await d.save();
      await p.addTransaction(
        Transaction(
          id: 'settle_old',
          title: 'Aung paid me back',
          amount: 700,
          date: DateTime.now(),
          isExpense: false,
          category: 'Other',
          paymentMethod: 'Cash',
        ),
      );
      p.loadDebts();
      expect(p.remainingOf(d), 0);
      expect(p.paidOf(d), 700);
      expect(p.settledDebts.length, 1);
      await p.unsettleDebt(d);
      expect(d.isSettled, isFalse);
      expect(p.remainingOf(d), 700);
      expect(p.transactions.length, 1); // only the original loan is left
    },
  );

  test(
    'a new install starts in simple mode and the choice is remembered',
    () async {
      expect(p.simpleMode, isTrue);
      p.setSimpleMode(false);
      expect(p.simpleMode, isFalse);
      await restartApp();
      expect(_newProvider().simpleMode, isFalse);
    },
  );

  test('people who already have data keep the full view', () async {
    await p.addTransaction(
      Transaction(
        id: 'old',
        title: 'Lunch',
        amount: 1000,
        date: DateTime.now(),
        isExpense: true,
        category: 'Food',
        paymentMethod: 'Cash',
      ),
    );
    // an older version never saved the setting
    await store.settings.delete('simpleMode');
    await restartApp();
    expect(_newProvider().simpleMode, isFalse);
  });

  test('debt: lent / borrowed money is not income or expense', () async {
    await p.addTransaction(
      _tx('pay', 5000, isExpense: false, category: 'Salary'),
    );
    await p.addDebt(debt('d1', 1000));
    await p.addDebt(debt('b1', 300, owedToMe: false, name: 'Mya'));
    expect(p.monthlyIncome, 5000);
    expect(p.monthlyExpense, 0);
    expect(p.walletBalance('Cash'), 5000 - 1000 + 300);
    // money that is lent out cannot be spent; borrowed money can
    expect(p.totalAvailableFunds, 5000 - 1000 + 300);
    await p.addPayment(p.activeDebts.firstWhere((d) => d.id == 'd1'), 400);
    expect(p.monthlyIncome, 5000);
    expect(p.monthlyExpense, 0);
    expect(p.totalAvailableFunds, 5000 - 1000 + 300 + 400);
  });

  test('debt: rows saved by an older version are repaired once', () async {
    await p.addTransaction(_tx('debt_old', 700));
    await p.addTransaction(_tx('dpay_old', 200, isExpense: false));
    await p.addTransaction(_tx('lunch', 50));
    expect(p.monthlyExpense, 750);
    await p.repairDebtRows();
    expect(p.monthlyExpense, 50);
    expect(p.monthlyIncome, 0);
    expect(p.walletBalance('Cash'), -700 + 200 - 50); // balances unchanged
    await p.repairDebtRows(); // running again changes nothing
    expect(p.monthlyExpense, 50);
  });

  test('savings: earlier confirmed savings do not come back', () async {
    final now = DateTime.now();
    final lastMonth = DateTime(now.year, now.month - 1, 15);
    await p.addTransaction(
      _tx('old', 1000, isExpense: false, category: 'Salary', date: lastMonth),
    );
    expect(p.realRollover, 1000);
    final start = p.budgetStartDate;
    final prev = DateTime(start.year, start.month - 1, start.day);
    final prevKey = prev.year * 10000 + prev.month * 100 + prev.day;
    await store.settings.put('savingsLog', <String, Object?>{
      '$prevKey': <String, Object?>{
        'total': 300.0,
        'parts': <String, Object?>{},
      },
    });
    expect(p.reservedSavingsBefore(p.budgetStartDate), 300);
    expect(p.realRollover, 700);
    expect(p.totalAvailableFunds, 700);
  });

  test('wallet: opening balance is carried money, not income', () async {
    final cash = p.rawWallets().firstWhere((w) => w.name == 'Cash');
    await p.addTransaction(_tx('lunch', 100));
    await p.setOpeningBalance(cash, 5000);
    expect(p.walletBalance('Cash'), 4900);
    expect(p.monthlyIncome, 0);
    expect(p.realRollover, 5000);
    expect(p.totalAvailableFunds, 5000);
    await p.setOpeningBalance(cash, 3000); // changes the same entry
    expect(p.walletBalance('Cash'), 2900);
    expect(p.transactions.where((t) => t.id.startsWith('opening_')).length, 1);
    await p.setOpeningBalance(cash, 0); // removes it
    expect(p.walletBalance('Cash'), -100);
  });

  test('wallet: balance adjustment matches the real money', () async {
    final cash = p.rawWallets().firstWhere((w) => w.name == 'Cash');
    await p.addTransaction(
      _tx('pay', 1000, isExpense: false, category: 'Salary'),
    );
    expect(await p.adjustWalletBalance(cash, 1000), 0); // already equal
    expect(await p.adjustWalletBalance(cash, 850), -150); // forgot to record
    expect(p.walletBalanceNow('Cash'), 850);
    expect(p.monthlyExpense, 150);
    expect(await p.adjustWalletBalance(cash, 900), 50);
    expect(p.walletBalanceNow('Cash'), 900);
  });

  test('stats: previous period spending', () async {
    final now = DateTime.now();
    await p.addTransaction(
      _tx('last', 400, date: DateTime(now.year, now.month - 1, 1)),
    );
    await p.addTransaction(_tx('now', 300));
    expect(p.statsPreviousExpense, 400);
    expect(p.statsTotalExpense, 300);
    p.setStatsFilterMode(StatsFilter.allTime);
    expect(p.statsPreviousExpense, isNull);
  });

  test('backup reminder: due after 10 entries, then monthly', () async {
    expect(p.backupDue, isFalse); // nothing worth saving yet
    for (var i = 0; i < 10; i++) {
      await p.addTransaction(_tx('t$i', 10));
    }
    expect(p.backupDue, isTrue); // never backed up
    p.snoozeBackupReminder();
    expect(p.backupDue, isFalse); // "Later"
    p.markBackupDone();
    expect(p.lastBackupAt, isNotNull);
    expect(p.backupDue, isFalse);
    final old = DateTime.now().subtract(const Duration(days: 31));
    await store.settings.put('lastBackupAt', old.toIso8601String());
    expect(p.backupDue, isTrue); // over 30 days
  });
}
