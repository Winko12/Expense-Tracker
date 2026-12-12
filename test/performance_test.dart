// Guards against slow-downs with a big ledger (10,000 rows). The limits are
// generous (a CI machine can be slow); they catch O(n^2) mistakes, not 20%.
import 'dart:io';
import 'dart:math';

import 'package:expense_tracker/data/app_database.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:expense_tracker/providers/expense_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_db.dart';

void main() {
  late Directory dir;
  late AppDatabase store;
  late ExpenseProvider p;
  const rows = 10000;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('expense_tracker_perf');
    store = await openTestDatabase('${dir.path}/perf.db');
    final box = store.transactions;

    final rnd = Random(7);
    final now = DateTime.now();
    const cats = ['Food', 'Transport', 'Shopping', 'Bills', 'Other'];
    await box.addAll([
      for (var i = 0; i < rows; i++)
        Transaction(
          id: 'id$i',
          title: 'Item ${rnd.nextInt(300)}',
          amount: (rnd.nextInt(200) + 1) * 100.0,
          date: DateTime(now.year, now.month, now.day - rnd.nextInt(1000)),
          isExpense: rnd.nextInt(8) != 0,
          category: cats[rnd.nextInt(cats.length)],
          paymentMethod: 'Cash',
        ),
    ]);
    p = ExpenseProvider()
      ..loadCategories()
      ..loadWallets()
      ..loadTransactions()
      ..loadDebts()
      ..loadRecurring()
      ..loadGoals()
      ..loadTemplates();
    for (final c in cats) {
      p.setCategoryBudget(c, 100000);
      p.setCategoryRollover(c, true);
    }
  });

  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });

  int timed(void Function() action) {
    final sw = Stopwatch()..start();
    action();
    return sw.elapsedMilliseconds;
  }

  test('screens that read many getters stay fast with 10,000 rows', () {
    p.notifyListeners();
    expect(timed(() => p.filteredTransactions) < 300, isTrue);
    p.notifyListeners();
    expect(
      timed(() {
            p.safeDailyLimit;
            p.realRemainingBalance;
            p.monthlyIncome;
            p.filteredSpendableBalance;
            for (final c in p.expenseCategories) {
              p.categoryAvailable(c);
            }
          }) <
          1000,
      isTrue,
    );
    p.notifyListeners();
    expect(timed(() => p.insights) < 1000, isTrue);
    expect(timed(() => p.monthlyTrend()) < 500, isTrue);
    expect(timed(() => p.suggestFor('Item 4')) < 1000, isTrue);
  });

  test('user actions stay fast with 10,000 rows', () async {
    final sw = Stopwatch()..start();
    await p.addTransaction(
      Transaction(
        id: 'new',
        title: 'New',
        amount: 100,
        date: DateTime.now(),
        isExpense: true,
        category: 'Food',
        paymentMethod: 'Cash',
      ),
    );
    expect(sw.elapsedMilliseconds < 1000, isTrue);
    final list = p.transactions;
    for (var i = 1; i < list.length; i++) {
      expect(!list[i - 1].date.isBefore(list[i].date), isTrue); // still sorted
    }
    sw.reset();
    final food = p.rawCategories.firstWhere((c) => c.name == 'Food');
    await p.updateCategory(food, 'Meals');
    expect(sw.elapsedMilliseconds < 5000, isTrue);
  });
}
