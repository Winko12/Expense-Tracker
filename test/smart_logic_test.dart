import 'package:expense_tracker/logic/envelope_math.dart';
import 'package:expense_tracker/logic/insights.dart';
import 'package:expense_tracker/logic/title_index.dart';
import 'package:expense_tracker/logic/tx_filter.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

Transaction tx(
  double amount, {
  DateTime? date,
  bool isExpense = true,
  String category = 'Food',
  String wallet = 'Cash',
  String title = 'x',
  bool transfer = false,
}) => Transaction(
  id: '${amount}_${date}_$title',
  title: title,
  amount: amount,
  date: date ?? DateTime(2026, 11, 10),
  isExpense: isExpense,
  category: category,
  paymentMethod: wallet,
  isTransfer: transfer,
);

void main() {
  group('TitleIndex', () {
    TitleIndex build() {
      final i = TitleIndex();
      void add(
        String t,
        String c,
        String w,
        double a,
        int day, {
        bool e = true,
      }) => i.add(
        title: t,
        isExpense: e,
        category: c,
        wallet: w,
        amount: a,
        date: DateTime(2026, 11, day),
      );
      add('Coffee', 'Food', 'Cash', 1500, 1);
      add('coffee ', 'Food', 'Cash', 1800, 2);
      add('Coffee', 'Entertainment', 'KBZPay', 2000, 3);
      add('Taxi', 'Transport', 'KBZPay', 5000, 4);
      add('Taxi to work', 'Transport', 'Cash', 6000, 5);
      add('Salary', 'Salary', 'KBZPay', 900000, 6, e: false);
      return i;
    }

    test('exact title: most used category, latest amount', () {
      final s = build().suggest('COFFEE')!;
      expect(s.category, 'Food');
      expect(s.wallet, 'Cash');
      expect(s.lastAmount, 2000); // newest entry
      expect(s.count, 3);
    });
    test('prefix and contains matching', () {
      expect(build().suggest('tax')!.category, 'Transport');
      expect(build().suggest('work')!.category, 'Transport');
    });
    test('income type is learned too', () {
      final s = build().suggest('Salary')!;
      expect(s.isExpense, isFalse);
    });
    test('unknown and empty input', () {
      expect(build().suggest('zzz'), isNull);
      expect(build().suggest('  '), isNull);
      expect(build().suggest('w'), isNull); // 1 letter is too vague
    });
  });

  group('TxFilter', () {
    final food = tx(500, category: 'Food', wallet: 'Cash');
    final pay = tx(900, isExpense: false, category: 'Salary', wallet: 'KBZPay');
    final move = tx(100, transfer: true, category: 'Transfer');

    test('none matches everything and is inactive', () {
      expect(TxFilter.none.isActive, isFalse);
      expect(TxFilter.none.matches(food), isTrue);
    });
    test('type', () {
      expect(const TxFilter(type: TxType.expense).matches(food), isTrue);
      expect(const TxFilter(type: TxType.expense).matches(pay), isFalse);
      expect(const TxFilter(type: TxType.income).matches(pay), isTrue);
      expect(const TxFilter(type: TxType.transfer).matches(move), isTrue);
      expect(const TxFilter(type: TxType.expense).matches(move), isFalse);
    });
    test('category and wallet sets', () {
      expect(const TxFilter(categories: {'Food'}).matches(food), isTrue);
      expect(const TxFilter(categories: {'Food'}).matches(pay), isFalse);
      expect(const TxFilter(wallets: {'KBZPay'}).matches(pay), isTrue);
      expect(const TxFilter(wallets: {'KBZPay'}).matches(food), isFalse);
    });
    test('amount range is inclusive', () {
      const f = TxFilter(minAmount: 500, maxAmount: 900);
      expect(f.matches(food), isTrue);
      expect(f.matches(pay), isTrue);
      expect(f.matches(move), isFalse);
    });
    test('date range is inclusive by day, open ended allowed', () {
      final f = TxFilter(
        from: DateTime(2026, 11, 10),
        to: DateTime(2026, 11, 10),
      );
      expect(f.matches(tx(1, date: DateTime(2026, 11, 10, 23, 59))), isTrue);
      expect(f.matches(tx(1, date: DateTime(2026, 11, 11))), isFalse);
      expect(TxFilter(from: DateTime(2026, 11, 1)).matches(food), isTrue);
    });
    test('activeCount counts conditions, not values', () {
      final f = const TxFilter(
        type: TxType.expense,
        categories: {'a', 'b'},
        minAmount: 1,
        maxAmount: 2,
      );
      expect(f.activeCount, 3);
    });
  });

  group('EnvelopeMath', () {
    test('unused money accumulates', () {
      expect(
        EnvelopeMath.carryIn(limit: 100, spentPreviousCycles: [60, 70]),
        70, // 40 left, then 40 + 100 - 70
      );
    });
    test('overspending never creates a debt', () {
      expect(
        EnvelopeMath.carryIn(limit: 100, spentPreviousCycles: [250, 50]),
        50,
      );
      expect(EnvelopeMath.carryIn(limit: 0, spentPreviousCycles: [1]), 0);
      expect(EnvelopeMath.carryIn(limit: 100, spentPreviousCycles: []), 0);
    });
    test('previous cycles: calendar months and fixed length', () {
      final m = EnvelopeMath.previousCycle(
        currentStart: DateTime(2026, 3, 1),
        durationDays: 31,
        calendarMonths: true,
        k: 1,
      );
      expect(m.start, DateTime(2026, 2, 1));
      expect(m.end, DateTime(2026, 2, 28));
      final f = EnvelopeMath.previousCycle(
        currentStart: DateTime(2026, 3, 5),
        durationDays: 20,
        calendarMonths: false,
        k: 2,
      );
      expect(f.start, DateTime(2026, 1, 24));
      expect(f.end, DateTime(2026, 2, 12));
    });
  });

  group('EnvelopeMath.cycleIndex', () {
    test('agrees with previousCycle ranges for both cycle kinds', () {
      for (final calendar in [true, false]) {
        final start = calendar ? DateTime(2026, 3, 1) : DateTime(2026, 3, 5);
        for (var back = -40; back < 400; back += 3) {
          final date = DateTime(2026, 3, 5 - back, 13);
          final k = EnvelopeMath.cycleIndex(
            currentStart: start,
            date: date,
            durationDays: 20,
            calendarMonths: calendar,
          );
          if (k == 0) {
            final first = EnvelopeMath.previousCycle(
              currentStart: start,
              durationDays: 20,
              calendarMonths: calendar,
              k: 1,
            );
            expect(date.isAfter(first.end), isTrue);
          } else {
            final r = EnvelopeMath.previousCycle(
              currentStart: start,
              durationDays: 20,
              calendarMonths: calendar,
              k: k,
            );
            final day = DateTime(date.year, date.month, date.day);
            expect(!day.isBefore(r.start) && !day.isAfter(r.end), isTrue);
          }
        }
      }
    });
  });

  group('InsightEngine', () {
    final now = DateTime(2026, 11, 20, 12);
    final start = DateTime(2026, 11, 1);
    final end = DateTime(2026, 11, 30);

    List<Insight> run(List<Transaction> t, {double remaining = 100000}) =>
        InsightEngine.compute(
          transactions: t,
          now: now,
          cycleStart: start,
          cycleEnd: end,
          remainingBalance: remaining,
        );

    Insight? find(List<Insight> l, InsightType t) {
      for (final i in l) {
        if (i.type == t) return i;
      }
      return null;
    }

    test('projection says when the money runs out', () {
      // 20 days elapsed, 100,000 spent -> 5,000/day; 10 days left need 50,000
      final l = run([
        tx(100000, date: DateTime(2026, 11, 2)),
      ], remaining: 30000);
      expect(find(l, InsightType.projectionRunOut)!.count, 6);
    });
    test('projection shows the surplus otherwise', () {
      final l = run([
        tx(20000, date: DateTime(2026, 11, 2)),
      ], remaining: 100000);
      expect(find(l, InsightType.projectionSurplus)!.value, 90000);
    });
    test('category up uses a like-for-like comparison', () {
      final l = run([
        tx(10000, category: 'Food', date: DateTime(2026, 10, 5)),
        tx(
          90000,
          category: 'Food',
          date: DateTime(2026, 10, 25),
        ), // after day 20
        tx(20000, category: 'Food', date: DateTime(2026, 11, 5)),
      ]);
      final up = find(l, InsightType.categoryUp)!;
      expect(up.name, 'Food');
      expect(up.value.round(), 100);
    });
    test('transfers are ignored', () {
      final l = run([
        tx(
          1000000,
          transfer: true,
          category: 'Transfer',
          date: DateTime(2026, 11, 3),
        ),
      ]);
      expect(find(l, InsightType.projectionRunOut), isNull);
    });
    test('savings rate and no-spend days', () {
      final l = run([
        tx(
          1000,
          isExpense: false,
          category: 'Salary',
          date: DateTime(2026, 11, 1),
        ),
        tx(250, date: DateTime(2026, 11, 2)),
      ]);
      expect(find(l, InsightType.savingsRate)!.value.round(), 75);
      expect(find(l, InsightType.noSpendDays)!.count, 19);
    });
    test('unusual recent expense is flagged', () {
      final usual = [
        for (var i = 0; i < 8; i++)
          tx(1000 + i * 10, category: 'Food', date: DateTime(2026, 10, 1 + i)),
      ];
      final l = run([
        ...usual,
        tx(
          9000,
          category: 'Food',
          title: 'Banquet',
          date: DateTime(2026, 11, 19),
        ),
      ]);
      final u = find(l, InsightType.unusualExpense)!;
      expect(u.name, 'Banquet');
    });
    test('week change appears for a big jump', () {
      final l = run([
        tx(1000, date: DateTime(2026, 11, 10)), // previous week
        tx(3000, date: DateTime(2026, 11, 18)), // this week
      ]);
      final w = find(l, InsightType.weekChange)!;
      expect(w.value.round(), 200);
    });
    test('nothing to say for an empty ledger', () {
      expect(run([]), isEmpty);
    });
  });
}
