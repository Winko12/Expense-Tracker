import 'package:expense_tracker/logic/csv_import.dart';
import 'package:expense_tracker/models/category_item.dart';
import 'package:expense_tracker/models/debt_item.dart';
import 'package:expense_tracker/models/goal_item.dart';
import 'package:expense_tracker/models/recurring_item.dart';
import 'package:expense_tracker/models/template_item.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:expense_tracker/models/wallet_item.dart';
import 'package:expense_tracker/services/backup_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BackupData sample() => BackupData(
    settings: {
      'isBurmese': true,
      'currencySymbol': 'Ks',
      'savingsValue': 20.0,
      'reminderHour': 20,
      'categoryBudgets': <String, double>{'Food': 50000.0},
      'categoryRollover': <String>['Food'],
    },
    categories: [CategoryItem(id: '1', name: 'Food', isExpense: true)],
    wallets: [WalletItem(id: '1', name: 'Cash')],
    transactions: [
      Transaction(
        id: 'a',
        title: 'Lunch, "special"',
        amount: 3500.5,
        date: DateTime(2026, 11, 20, 12, 30),
        isExpense: true,
        category: 'Food',
        paymentMethod: 'Cash',
        note: 'with friends',
      ),
      Transaction(
        id: 'transfer_out_x',
        title: 'Transfer to KBZPay',
        amount: 1000,
        date: DateTime(2026, 11, 21),
        isExpense: true,
        category: 'Transfer',
        paymentMethod: 'Cash',
        isTransfer: true,
      ),
    ],
    debts: [
      DebtItem(
        id: 'd1',
        personName: 'Aung',
        amount: 500,
        date: DateTime(2026, 11, 1),
        isOwedToMe: true,
        paymentMethod: 'Cash',
        isSettled: true,
        settledDate: DateTime(2026, 11, 5),
      ),
    ],
    recurring: [
      RecurringItem(
        id: 'r1',
        title: 'Rent',
        amount: 200000,
        isExpense: true,
        category: 'Bills',
        paymentMethod: 'Cash',
        frequency: 1,
        startDate: DateTime(2026, 1, 31),
        lastGenerated: DateTime(2026, 10, 31),
      ),
    ],
    templates: [
      TemplateItem(
        id: 't1',
        title: 'Coffee',
        amount: 1500,
        isExpense: true,
        category: 'Food',
        paymentMethod: 'Cash',
        uses: 4,
      ),
    ],
    goals: [
      GoalItem(
        id: 'g1',
        name: 'Phone',
        targetAmount: 900,
        savedAmount: 250,
        deadline: DateTime(2027, 3, 1),
      ),
    ],
  );

  group('BackupCodec', () {
    test('round trip keeps every field', () {
      final back = BackupCodec.decode(BackupCodec.encode(sample()));
      expect(back.categories.single.name, 'Food');
      expect(back.wallets.single.name, 'Cash');
      expect(back.transactions.length, 2);
      expect(back.transactions[0].title, 'Lunch, "special"');
      expect(back.transactions[0].amount, 3500.5);
      expect(back.transactions[0].note, 'with friends');
      expect(back.transactions[0].date, DateTime(2026, 11, 20, 12, 30));
      expect(back.transactions[1].isTransfer, isTrue);
      expect(back.debts.single.isSettled, isTrue);
      expect(back.debts.single.settledDate, DateTime(2026, 11, 5));
      expect(back.recurring.single.lastGenerated, DateTime(2026, 10, 31));
      expect(back.recurring.single.isActive, isTrue);
      expect(back.templates.single.title, 'Coffee');
      expect(back.templates.single.uses, 4);
      expect(back.settings['categoryRollover'], ['Food']);
      expect(back.goals.single.name, 'Phone');
      expect(back.goals.single.savedAmount, 250);
      expect(back.goals.single.deadline, DateTime(2027, 3, 1));
      expect(back.settings['isBurmese'], true);
      expect(back.settings['reminderHour'], 20);
      expect((back.settings['categoryBudgets'] as Map)['Food'], 50000.0);
    });

    test('rejects garbage and foreign files', () {
      expect(
        () => BackupCodec.decode('not json'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => BackupCodec.decode('[1,2]'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => BackupCodec.decode('{"app":"other","version":1}'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => BackupCodec.decode('{"app":"expense_tracker","version":99}'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a transaction with a broken field', () {
      const bad =
          '{"app":"expense_tracker","version":1,"transactions":[{"id":"a"}]}';
      expect(() => BackupCodec.decode(bad), throwsA(isA<FormatException>()));
    });
  });

  group('parseTransactionsCsv', () {
    test('reads the app export format', () {
      const csv =
          'Date,Title,Category,Wallet,Type,Amount\n'
          '2026-11-20,Lunch,Food,Cash,Expense,3500\n'
          '2026-11-21,Salary,Salary,KBZPay,Income,"1,200,000"\n';
      final r = parseTransactionsCsv(csv);
      expect(r.rows.length, 2);
      expect(r.invalidRows, 0);
      expect(r.rows[0].isExpense, isTrue);
      expect(r.rows[1].amount, 1200000.0);
      expect(r.rows[1].wallet, 'KBZPay');
    });
    test('optional Note column', () {
      final r = parseTransactionsCsv(
        'date,title,type,amount,note\n2026-11-20,Tea,expense,500,"with, comma"\n',
      );
      expect(r.rows.single.note, 'with, comma');
    });
    test('counts invalid rows and fills defaults', () {
      const csv =
          'date,title,type,amount\n'
          '2026-11-20,Tea,expense,500\n'
          'bad,Tea,expense,500\n'
          '2026-11-20,,expense,500\n'
          '2026-11-20,Tea,refund,500\n'
          '2026-11-20,Tea,expense,-5\n';
      final r = parseTransactionsCsv(csv);
      expect(r.rows.length, 1);
      expect(r.invalidRows, 4);
      expect(r.rows.single.category, 'Other');
      expect(r.rows.single.wallet, 'Cash');
    });
    test('d/m/y dates and wrong header', () {
      final r = parseTransactionsCsv(
        'date,title,type,amount\n5/11/2026,x,income,10\n',
      );
      expect(r.rows.single.date, DateTime(2026, 11, 5));
      expect(
        () => parseTransactionsCsv('a,b\n1,2'),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
