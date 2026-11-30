import 'package:expense_tracker/logic/debt_math.dart';
import 'package:expense_tracker/logic/money_format.dart';
import 'package:expense_tracker/logic/report_math.dart';
import 'package:expense_tracker/logic/report_text.dart';
import 'package:expense_tracker/logic/split_math.dart';
import 'package:expense_tracker/logic/stable_id.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

Transaction tx(
  double amount,
  DateTime date, {
  bool isExpense = true,
  String category = 'Food',
  String wallet = 'Cash',
  String title = 'x',
  bool transfer = false,
}) => Transaction(
  id: '$amount$date$title',
  title: title,
  amount: amount,
  date: date,
  isExpense: isExpense,
  category: category,
  paymentMethod: wallet,
  isTransfer: transfer,
);

void main() {
  group('SplitMath', () {
    test('shares always add up to the total', () {
      final s = SplitMath.equalShares(10, 3);
      expect(s, [3.34, 3.33, 3.33]);
      expect(s.reduce((a, b) => a + b), closeTo(10, 0.0001));
      expect(SplitMath.equalShares(90000, 4), [22500, 22500, 22500, 22500]);
      expect(SplitMath.equalShares(5, 0), isEmpty);
    });
    test('my share is what the friends did not take', () {
      expect(SplitMath.myShare(30000, [10000, 10000]), 10000);
      expect(SplitMath.myShare(100, [60, 50]), -10); // over-allocated
    });
  });

  group('DebtMath', () {
    test('remaining and progress', () {
      expect(DebtMath.remaining(1000, 400), 600);
      expect(DebtMath.remaining(1000, 1200), 0);
      expect(DebtMath.progress(1000, 250), 0.25);
      expect(DebtMath.progress(0, 5), 0);
    });
    test('due status', () {
      final now = DateTime(2026, 11, 20, 15);
      expect(DebtMath.dueStatus(null, now), DueStatus.none);
      expect(
        DebtMath.dueStatus(DateTime(2026, 11, 19), now),
        DueStatus.overdue,
      );
      expect(DebtMath.dueStatus(DateTime(2026, 11, 20), now), DueStatus.today);
      expect(DebtMath.dueStatus(DateTime(2026, 11, 23), now), DueStatus.soon);
      expect(DebtMath.dueStatus(DateTime(2026, 11, 24), now), DueStatus.later);
      expect(DebtMath.daysUntil(DateTime(2026, 11, 18), now), -2);
    });
    test('person key ignores case and spaces', () {
      expect(DebtMath.personKey(' Aung '), DebtMath.personKey('aung'));
    });
  });

  group('stable ids', () {
    test('same input, same id; different input, different id', () {
      expect(notificationIdFor('debt:abc'), notificationIdFor('debt:abc'));
      expect(
        notificationIdFor('debt:abc') != notificationIdFor('debt:abd'),
        isTrue,
      );
      final id = notificationIdFor('x');
      expect(id >= 100000000 && id < 200000000, isTrue);
    });
  });

  group('ReportMath', () {
    final now = DateTime(2026, 11, 25, 12); // a Wednesday

    test('week is Monday..Sunday, month and year edges', () {
      final w = ReportMath.periodStart(
        ReportPeriod.week,
        DateTime(2026, 11, 25),
      );
      expect(w, DateTime(2026, 11, 23));
      expect(
        ReportMath.periodEnd(ReportPeriod.week, DateTime(2026, 11, 25)),
        DateTime(2026, 11, 29),
      );
      expect(
        ReportMath.periodEnd(ReportPeriod.month, DateTime(2026, 2, 10)),
        DateTime(2026, 2, 28),
      );
      expect(
        ReportMath.periodEnd(ReportPeriod.year, DateTime(2026, 6, 1)),
        DateTime(2026, 12, 31),
      );
    });
    test('shift keeps whole periods', () {
      expect(
        ReportMath.shift(ReportPeriod.month, DateTime(2026, 3, 31), -1),
        DateTime(2026, 2, 1),
      );
      expect(
        ReportMath.shift(ReportPeriod.year, DateTime(2026, 5, 5), 1),
        DateTime(2027, 1, 1),
      );
      expect(
        ReportMath.shift(ReportPeriod.week, DateTime(2026, 11, 25), -1),
        DateTime(2026, 11, 18),
      );
    });

    test('monthly totals, categories, previous period and transfers', () {
      final r = ReportMath.build(
        transactions: [
          tx(1000, DateTime(2026, 11, 2), isExpense: false, category: 'Salary'),
          tx(300, DateTime(2026, 11, 3), category: 'Food', title: 'Lunch'),
          tx(100, DateTime(2026, 11, 4), category: 'Food'),
          tx(
            600,
            DateTime(2026, 11, 20),
            category: 'Bills',
            title: 'Rent',
            wallet: 'KBZPay',
          ),
          tx(999, DateTime(2026, 11, 5), transfer: true, category: 'Transfer'),
          tx(200, DateTime(2026, 10, 10), category: 'Food'), // previous month
          tx(800, DateTime(2026, 10, 1), isExpense: false, category: 'Salary'),
          tx(50, DateTime(2026, 9, 10)), // two months ago: ignored
        ],
        period: ReportPeriod.month,
        anchor: DateTime(2026, 11, 10),
        now: now,
      );
      expect(r.income, 1000);
      expect(r.expense, 1000);
      expect(r.net, 0);
      expect(r.prevExpense, 200);
      expect(r.prevIncome, 800);
      expect(r.expenseChangePct, 400);
      expect(r.savingsRate, 0);
      expect(r.transactionCount, 4); // transfer + old months excluded
      expect(r.categories.first.name, 'Bills');
      expect(r.categories.first.share, 60);
      expect(r.topExpenses.first.title, 'Rent');
      expect(r.wallets.first.name, 'KBZPay');
      expect(r.series.length, 30);
      expect(r.series[1].income, 1000); // Nov 2 (index 0 = Nov 1)
    });

    test('series, elapsed and no-spend days for a running week', () {
      final r = ReportMath.build(
        transactions: [
          tx(100, DateTime(2026, 11, 23)),
          tx(50, DateTime(2026, 11, 25)),
        ],
        period: ReportPeriod.week,
        anchor: now,
        now: now,
      );
      expect(r.series.length, 7);
      expect(r.elapsedDays, 3); // Mon, Tue, Wed
      expect(r.noSpendDays, 1); // Tuesday
      expect(r.averagePerDay, 50);
      expect(r.biggest!.expense, 100);
    });

    test('yearly report has 12 monthly bars', () {
      final r = ReportMath.build(
        transactions: [
          tx(10, DateTime(2026, 1, 5)),
          tx(20, DateTime(2026, 12, 5)),
        ],
        period: ReportPeriod.year,
        anchor: now,
        now: now,
      );
      expect(r.series.length, 12);
      expect(r.series.first.expense, 10);
      expect(r.series.last.expense, 20);
      expect(r.noSpendDays, 0);
    });

    test('an empty period is flagged', () {
      final r = ReportMath.build(
        transactions: const [],
        period: ReportPeriod.month,
        anchor: now,
        now: now,
      );
      expect(r.isEmpty, isTrue);
      expect(r.savingsRate, isNull);
      expect(r.expenseChangePct, isNull);
    });
  });

  group('ReportText', () {
    test('plain text summary', () {
      final r = ReportMath.build(
        transactions: [
          tx(1000, DateTime(2026, 11, 2), isExpense: false, category: 'Salary'),
          tx(400, DateTime(2026, 11, 3), category: 'Food', title: 'Lunch'),
        ],
        period: ReportPeriod.month,
        anchor: DateTime(2026, 11, 10),
        now: DateTime(2026, 11, 25),
      );
      final text = ReportText.compose(
        r,
        t: (s) => s,
        money: const MoneyFormat('Ks'),
        date: (d) => '${d.month}/${d.day}',
      );
      expect(text.contains('Monthly Report  (11/1 - 11/30)'), isTrue);
      expect(text.contains('Income: Ks 1,000'), isTrue);
      expect(text.contains('Net: Ks 600'), isTrue);
      expect(text.contains('Savings rate: 60%'), isTrue);
      expect(text.contains('- Food: Ks 400 (100%)'), isTrue);
      expect(text.contains('Biggest expense: Lunch (Ks 400)'), isTrue);
    });
  });
}
