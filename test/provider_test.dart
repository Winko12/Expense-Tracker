// Integration tests for ExpenseProvider with a real (temporary) Hive database.
// Run with: flutter test
import 'dart:io';

import 'package:expense_tracker/models/category_item.dart';
import 'package:expense_tracker/models/debt_item.dart';
import 'package:expense_tracker/models/goal_item.dart';
import 'package:expense_tracker/models/recurring_item.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:expense_tracker/models/wallet_item.dart';
import 'package:expense_tracker/providers/expense_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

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
  ..loadGoals();

void main() {
  late Directory dir;
  late ExpenseProvider p;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('expense_tracker_test');
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(0))
      Hive.registerAdapter(TransactionAdapter());
    if (!Hive.isAdapterRegistered(1))
      Hive.registerAdapter(CategoryItemAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(DebtItemAdapter());
    if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(WalletItemAdapter());
    if (!Hive.isAdapterRegistered(4))
      Hive.registerAdapter(RecurringItemAdapter());
    if (!Hive.isAdapterRegistered(5)) Hive.registerAdapter(GoalItemAdapter());
    await Hive.openBox<Transaction>('transactionsBox');
    await Hive.openBox<CategoryItem>('categoriesBox');
    await Hive.openBox<DebtItem>('debtsBox');
    await Hive.openBox<WalletItem>('walletsBox');
    await Hive.openBox<RecurringItem>('recurringBox');
    await Hive.openBox<GoalItem>('goalsBox');
    await Hive.openBox('settingsBox');
    p = _newProvider();
  });

  tearDown(() async {
    await Hive.close();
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
    await Hive.box<Transaction>('transactionsBox').close();
    await Hive.openBox<Transaction>('transactionsBox');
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
    await Hive.box('settingsBox').clear();
    await p.addTransaction(_tx('a', 1));
    expect(_newProvider().onboardingDone, isTrue);
  });
}
