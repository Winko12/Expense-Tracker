// Tests for the SQLite layer and for the one-time Hive -> SQLite import.
// They use a real SQLite database file on the desktop.
import 'dart:io';

import 'package:expense_tracker/data/app_database.dart';
import 'package:expense_tracker/data/legacy_hive_import.dart';
import 'package:expense_tracker/models/category_item.dart';
import 'package:expense_tracker/models/debt_item.dart';
import 'package:expense_tracker/models/debt_payment.dart';
import 'package:expense_tracker/models/goal_item.dart';
import 'package:expense_tracker/models/recurring_item.dart';
import 'package:expense_tracker/models/template_item.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:expense_tracker/models/wallet_item.dart';
import 'package:expense_tracker/providers/expense_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_db.dart';

Transaction _tx(String id, double amount, {DateTime? date}) => Transaction(
  id: id,
  title: 'Item $id',
  amount: amount,
  date: date ?? DateTime(2026, 3, 14, 9, 30),
  isExpense: true,
  category: 'Food',
  paymentMethod: 'Cash',
);

void main() {
  late Directory dir;
  late String dbPath;
  late AppDatabase store;

  Future<void> restartApp() async {
    await store.close();
    store = await openTestDatabase(dbPath);
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('expense_tracker_sqlite');
    dbPath = '${dir.path}/test.db';
    store = await openTestDatabase(dbPath);
  });

  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });

  group('records survive a restart', () {
    test('every model keeps every field', () async {
      final due = DateTime(2030, 1, 5);
      final settled = DateTime(2030, 1, 9, 18, 45);
      await store.transactions.add(
        Transaction(
          id: 't1',
          title: 'ကော်ဖီ ☕',
          amount: 1500.5,
          date: DateTime(2026, 3, 14, 9, 30),
          isExpense: false,
          category: 'Salary',
          paymentMethod: 'KBZPay',
          isTransfer: true,
          note: 'with milk',
          receiptPath: '/data/r.jpg',
        ),
      );
      await store.categories.add(
        CategoryItem(id: 'c1', name: 'အစားအစာ', isExpense: true),
      );
      await store.wallets.add(WalletItem(id: 'w1', name: 'AYA Pay'));
      await store.debts.add(
        DebtItem(
          id: 'd1',
          personName: 'Mg Mg',
          amount: 2500.25,
          date: DateTime(2026, 1, 2),
          isOwedToMe: true,
          isSettled: true,
          paymentMethod: 'Cash',
          settledDate: settled,
          dueDate: due,
          note: 'Dinner',
        ),
      );
      await store.payments.add(
        DebtPayment(
          id: 'p1',
          debtId: 'd1',
          amount: 500,
          date: DateTime(2026, 2, 1),
          paymentMethod: 'Cash',
        ),
      );
      await store.recurring.add(
        RecurringItem(
          id: 'r1',
          title: 'Rent',
          amount: 90000,
          isExpense: true,
          category: 'Bills',
          paymentMethod: 'Cash',
          frequency: 1,
          startDate: DateTime(2026, 1, 1),
          lastGenerated: DateTime(2026, 2, 1),
          isActive: false,
        ),
      );
      await store.goals.add(
        GoalItem(
          id: 'g1',
          name: 'Phone',
          targetAmount: 800000,
          savedAmount: 125000.75,
          deadline: DateTime(2027, 6, 30),
        ),
      );
      await store.templates.add(
        TemplateItem(
          id: 'tp1',
          title: 'Coffee',
          amount: 1500,
          isExpense: true,
          category: 'Food',
          paymentMethod: 'Cash',
          uses: 7,
        ),
      );

      await restartApp();

      final t = store.transactions.values.single;
      expect(t.title, 'ကော်ဖီ ☕');
      expect(t.amount, 1500.5);
      expect(t.date, DateTime(2026, 3, 14, 9, 30));
      expect(t.isExpense, isFalse);
      expect(t.isTransfer, isTrue);
      expect(t.note, 'with milk');
      expect(t.receiptPath, '/data/r.jpg');
      expect(store.categories.values.single.name, 'အစားအစာ');
      expect(store.wallets.values.single.name, 'AYA Pay');
      final d = store.debts.values.single;
      expect(d.amount, 2500.25);
      expect(d.isOwedToMe, isTrue);
      expect(d.isSettled, isTrue);
      expect(d.settledDate, settled);
      expect(d.dueDate, due);
      expect(d.note, 'Dinner');
      expect(store.payments.values.single.debtId, 'd1');
      final r = store.recurring.values.single;
      expect(r.isActive, isFalse);
      expect(r.lastGenerated, DateTime(2026, 2, 1));
      final g = store.goals.values.single;
      expect(g.savedAmount, 125000.75);
      expect(g.deadline, DateTime(2027, 6, 30));
      expect(store.templates.values.single.uses, 7);
    });

    test('nullable fields stay null', () async {
      await store.debts.add(
        DebtItem(
          id: 'd',
          personName: 'A',
          amount: 1,
          date: DateTime(2026, 1, 1),
          isOwedToMe: false,
          paymentMethod: 'Cash',
        ),
      );
      await store.goals.add(
        GoalItem(id: 'g', name: 'G', targetAmount: 10, savedAmount: 0),
      );
      await store.transactions.add(_tx('a', 1));
      await restartApp();
      expect(store.debts.values.single.dueDate, isNull);
      expect(store.debts.values.single.settledDate, isNull);
      expect(store.goals.values.single.deadline, isNull);
      expect(store.transactions.values.single.receiptPath, isNull);
    });

    test('order is kept and new keys continue after a restart', () async {
      for (final id in ['a', 'b', 'c']) {
        await store.transactions.add(_tx(id, 1));
      }
      await restartApp();
      expect(store.transactions.values.map((t) => t.id), ['a', 'b', 'c']);
      await store.transactions.add(_tx('d', 1));
      await restartApp();
      expect(store.transactions.values.map((t) => t.id), ['a', 'b', 'c', 'd']);
    });

    test('save() and delete() are written to disk', () async {
      await store.transactions.add(_tx('a', 10));
      await store.transactions.add(_tx('b', 20));
      final a = store.transactions.values.first;
      a.amount = 99;
      a.note = 'edited';
      await a.save();
      await store.transactions.values.last.delete();
      expect(store.transactions.length, 1);
      await restartApp();
      expect(store.transactions.length, 1);
      expect(store.transactions.values.single.amount, 99);
      expect(store.transactions.values.single.note, 'edited');
    });

    test('putAll saves many changed records at once', () async {
      await store.transactions.addAll([_tx('a', 1), _tx('b', 2), _tx('c', 3)]);
      final changed = <dynamic, Transaction>{};
      for (final t in store.transactions.values) {
        t.paymentMethod = 'KBZPay';
        changed[t.key] = t;
      }
      await store.transactions.putAll(changed);
      await restartApp();
      expect(
        store.transactions.values.every((t) => t.paymentMethod == 'KBZPay'),
        isTrue,
      );
    });

    test('clear() empties the table on disk', () async {
      await store.transactions.addAll([_tx('a', 1), _tx('b', 2)]);
      expect(await store.transactions.clear(), 2);
      await restartApp();
      expect(store.transactions.isEmpty, isTrue);
    });

    test('a copy that was never stored cannot be saved', () async {
      final copy = _tx('a', 1);
      expect(copy.save, throwsA(isA<StateError>()));
      await store.transactions.add(copy);
      expect(() => store.transactions.add(copy), throwsA(isA<StateError>()));
    });
  });

  group('settings', () {
    test('values keep their type after a restart', () async {
      await store.settings.put('flag', true);
      await store.settings.put('hour', 20);
      await store.settings.put('percent', 20.0);
      await store.settings.put('currency', 'Ks');
      await store.settings.put('list', ['a', 'b']);
      await store.settings.put('map', {'Food': 1000.5, 'Bills': 2000.0});
      await restartApp();
      final s = store.settings;
      expect(s.get('flag'), isTrue);
      expect(s.get('hour'), isA<int>());
      expect(s.get('hour'), 20);
      expect(s.get('percent'), isA<double>());
      expect(s.get('currency'), 'Ks');
      expect(s.get('list'), ['a', 'b']);
      expect((s.get('map') as Map)['Food'], 1000.5);
      expect(s.get('missing', defaultValue: 5), 5);
      expect(s.containsKey('flag'), isTrue);
    });

    test('delete and overwrite', () async {
      await store.settings.put('a', 1);
      await store.settings.put('a', 2);
      await store.settings.put('b', 3);
      await store.settings.delete('b');
      await restartApp();
      expect(store.settings.get('a'), 2);
      expect(store.settings.containsKey('b'), isFalse);
    });
  });

  group('batch (one transaction)', () {
    test('everything is saved together', () async {
      await store.batch(() async {
        await store.transactions.add(_tx('a', 1));
        await store.categories.add(
          CategoryItem(id: 'c', name: 'X', isExpense: true),
        );
        await store.settings.put('k', 'v');
      });
      await restartApp();
      expect(store.transactions.length, 1);
      expect(store.categories.length, 1);
      expect(store.settings.get('k'), 'v');
    });

    test('an error inside rolls everything back', () async {
      await store.transactions.add(_tx('keep', 5));
      await expectLater(
        store.batch(() async {
          await store.transactions.clear();
          await store.transactions.add(_tx('new', 1));
          throw StateError('boom');
        }),
        throwsA(isA<StateError>()),
      );
      // memory is back to what is on disk
      expect(store.transactions.values.map((t) => t.id), ['keep']);
      await restartApp();
      expect(store.transactions.values.map((t) => t.id), ['keep']);
    });

    test('a wipe + refill is all or nothing', () async {
      await store.transactions.addAll([_tx('a', 1), _tx('b', 2)]);
      await store.batch(() async {
        await store.transactions.clear();
        await store.transactions.addAll([_tx('x', 7), _tx('y', 8)]);
      });
      await restartApp();
      expect(store.transactions.values.map((t) => t.id), ['x', 'y']);
    });
  });

  group('one-time Hive import', () {
    LegacySnapshot sample() => LegacySnapshot(
      // Hive keys have gaps after deletions; the order must stay the same.
      transactions: [
        MapEntry(3, _tx('a', 1000)),
        MapEntry(7, _tx('b', 250.5)),
        MapEntry(9, _tx('c', 99.25)),
      ],
      categories: [
        MapEntry(0, CategoryItem(id: '1', name: 'Food', isExpense: true)),
        MapEntry(1, CategoryItem(id: '7', name: 'Salary', isExpense: false)),
      ],
      wallets: [MapEntry(0, WalletItem(id: '1', name: 'Cash'))],
      debts: [
        MapEntry(
          2,
          DebtItem(
            id: 'd1',
            personName: 'Mg Mg',
            amount: 500,
            date: DateTime(2026, 1, 1),
            isOwedToMe: true,
            paymentMethod: 'Cash',
            dueDate: DateTime(2026, 5, 1),
            note: 'Dinner',
          ),
        ),
      ],
      goals: [
        MapEntry(
          0,
          GoalItem(id: 'g1', name: 'Phone', targetAmount: 100, savedAmount: 10),
        ),
      ],
      settings: {
        'isBurmese': true,
        'currencySymbol': 'Ks',
        'savingsValue': 20.0,
        'reminderHour': 20,
        'categoryBudgets': <dynamic, dynamic>{'Food': 5000.0},
        'guideDone': <dynamic>['intro'],
      },
    );

    test('copies every record, keeps order and keys, sets the flag', () async {
      final result = await LegacyHiveImport.run(
        store,
        reader: () async => sample(),
      );
      expect(result, LegacyImportResult.imported);
      expect(store.transactions.values.map((t) => t.id), ['a', 'b', 'c']);
      expect(store.transactions.values.map((t) => t.key), [3, 7, 9]);
      expect(store.categories.length, 2);
      expect(store.wallets.values.single.name, 'Cash');
      expect(store.debts.values.single.note, 'Dinner');
      expect(store.goals.values.single.savedAmount, 10);
      expect(store.settings.get('isBurmese'), isTrue);
      expect(store.settings.get('savingsValue'), 20.0);
      expect((store.settings.get('categoryBudgets') as Map)['Food'], 5000.0);

      await restartApp();
      expect(store.transactions.values.map((t) => t.key), [3, 7, 9]);
      expect(await store.getMeta(LegacyHiveImport.metaKey), isNotNull);
      // the next new row gets a key after the old ones
      await store.transactions.add(_tx('d', 1));
      expect(store.transactions.values.last.key, 10);
    });

    test('runs only once', () async {
      await LegacyHiveImport.run(store, reader: () async => sample());
      var asked = false;
      final again = await LegacyHiveImport.run(
        store,
        reader: () async {
          asked = true;
          return sample();
        },
      );
      expect(again, LegacyImportResult.alreadyDone);
      expect(asked, isFalse);
      expect(store.transactions.length, 3);
    });

    test('fresh install (no Hive data) just sets the flag', () async {
      final result = await LegacyHiveImport.run(
        store,
        reader: () async => null,
      );
      expect(result, LegacyImportResult.noLegacyData);
      expect(await store.getMeta(LegacyHiveImport.metaKey), isNotNull);
      expect(store.transactions.isEmpty, isTrue);
    });

    test('existing SQLite data is never overwritten', () async {
      await store.transactions.add(_tx('mine', 5));
      final result = await LegacyHiveImport.run(
        store,
        reader: () async => sample(),
      );
      expect(result, LegacyImportResult.skippedNotEmpty);
      expect(store.transactions.values.map((t) => t.id), ['mine']);
    });

    test('a failed copy rolls back and can be retried', () async {
      final bad = LegacySnapshot(
        transactions: [
          MapEntry(1, _tx('a', 1)),
          MapEntry(1, _tx('b', 2)), // same key twice -> database refuses
        ],
        categories: [
          MapEntry(0, CategoryItem(id: '1', name: 'Food', isExpense: true)),
        ],
      );
      await expectLater(
        LegacyHiveImport.run(store, reader: () async => bad),
        throwsA(anything),
      );
      await restartApp();
      expect(store.transactions.isEmpty, isTrue);
      expect(store.categories.isEmpty, isTrue); // nothing half-copied
      expect(await store.getMeta(LegacyHiveImport.metaKey), isNull);

      final retry = await LegacyHiveImport.run(
        store,
        reader: () async => sample(),
      );
      expect(retry, LegacyImportResult.imported);
      expect(store.transactions.length, 3);
    });

    test('the provider works on top of imported data', () async {
      await LegacyHiveImport.run(store, reader: () async => sample());
      final p = ExpenseProvider()
        ..loadCategories()
        ..loadWallets()
        ..loadTransactions();
      expect(p.transactions.length, 3);
      expect(p.isBurmese, isTrue);
      expect(p.onboardingDone, isTrue);
      expect(p.categoryBudgets['Food'], 5000.0);
      // defaults are NOT added on top of imported categories
      expect(p.rawCategories.length, 2);
    });
  });

  group('health check', () {
    test('a normal database is healthy', () async {
      await store.transactions.addAll([_tx('a', 1), _tx('b', 2)]);
      final r = await store.checkHealth();
      expect(r.sqliteOk, isTrue);
      expect(r.isHealthy, isTrue);
      expect(r.rowCounts['transactions'], 2);
    });

    test('finds duplicate ids', () async {
      await store.transactions.addAll([_tx('same', 1), _tx('same', 2)]);
      final r = await store.checkHealth();
      expect(r.duplicateIds, 1);
      expect(r.isHealthy, isFalse);
    });

    test('finds debt payments without a debt', () async {
      await store.payments.add(
        DebtPayment(
          id: 'p',
          debtId: 'missing',
          amount: 5,
          date: DateTime(2026, 1, 1),
          paymentMethod: 'Cash',
        ),
      );
      expect((await store.checkHealth()).orphanPayments, 1);
    });

    test('finds half a transfer', () async {
      await store.transactions.add(_tx('transfer_out_9', 5));
      expect((await store.checkHealth()).unpairedTransfers, 1);
      await store.transactions.add(_tx('transfer_in_9', 5));
      expect((await store.checkHealth()).unpairedTransfers, 0);
    });
  });
}
