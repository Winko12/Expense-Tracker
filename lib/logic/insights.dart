import 'dart:math';

import '../models/transaction.dart';
import 'budget_math.dart';
import 'money.dart';

enum InsightType {
  projectionRunOut, // count = days the money lasts
  projectionSurplus, // value = expected money left at the end
  categoryUp, // name, value = % more, value2 = spent now
  categoryDown, // name, value = % less, value2 = spent now
  weekChange, // value = % change, value2 = spent in the last 7 days
  unusualExpense, // name = title, value = amount, value2 = usual amount
  topCategory, // name, value = share %
  savingsRate, // value = %
  noSpendDays, // count
}

class Insight {
  final InsightType type;
  final String name;
  final double value;
  final double value2;
  final int count;

  const Insight(
    this.type, {
    this.name = '',
    this.value = 0,
    this.value2 = 0,
    this.count = 0,
  });

  /// Good news (green) or something to look at (orange).
  bool get isPositive =>
      type == InsightType.projectionSurplus ||
      type == InsightType.categoryDown ||
      type == InsightType.noSpendDays ||
      (type == InsightType.savingsRate && value >= 20) ||
      (type == InsightType.weekChange && value < 0);
}

class _Row {
  final DateTime date;
  final int day; // epoch day
  final double amount;
  final String category;
  final String title;
  const _Row(this.date, this.day, this.amount, this.category, this.title);
}

/// Turns the ledger into a few short, useful observations. Pure Dart.
/// Works on integer day numbers and ignores rows older than anything it
/// looks at, so it stays fast with tens of thousands of transactions.
class InsightEngine {
  const InsightEngine._();

  static List<Insight> compute({
    required List<Transaction> transactions,
    required DateTime now,
    required DateTime cycleStart,
    required DateTime cycleEnd,
    required double remainingBalance,
  }) {
    final todayDay = BudgetMath.epochDay(now);
    final cycleStartDay = BudgetMath.epochDay(cycleStart);
    final cycleEndDay = BudgetMath.epochDay(cycleEnd);
    final prevMonthStart = DateTime(now.year, now.month - 1, 1);
    final cutoff = min(
      min(cycleStartDay, todayDay - 100),
      BudgetMath.epochDay(prevMonthStart),
    );

    // One pass: collect recent expenses and this month's income.
    final rows = <_Row>[];
    var income = 0.0;
    for (final t in transactions) {
      if (t.isTransfer) continue;
      if (t.isExpense) {
        final day = BudgetMath.epochDay(t.date);
        if (day >= cutoff) {
          rows.add(_Row(t.date, day, t.amount, t.category, t.title));
        }
      } else if (t.date.year == now.year && t.date.month == now.month) {
        income += t.amount;
      }
    }
    income = roundMoney(income);
    final result = <Insight>[];

    // ---- 1. projection for the budget cycle ----
    var cycleSpent = 0.0;
    for (final r in rows) {
      if (r.day >= cycleStartDay && r.day <= cycleEndDay) {
        cycleSpent += r.amount;
      }
    }
    cycleSpent = roundMoney(cycleSpent);
    final totalDays = cycleEndDay - cycleStartDay + 1;
    final elapsed = max(1, todayDay - cycleStartDay + 1);
    final daysLeft = totalDays - elapsed;
    if (cycleSpent > 0 && daysLeft > 0 && remainingBalance > 0) {
      final dailyAverage = cycleSpent / elapsed;
      final projected = dailyAverage * daysLeft;
      if (projected > remainingBalance) {
        final lasts = (remainingBalance / dailyAverage).floor();
        result.add(Insight(InsightType.projectionRunOut, count: lasts));
      } else {
        result.add(
          Insight(
            InsightType.projectionSurplus,
            value: roundMoney(remainingBalance - projected),
          ),
        );
      }
    }

    // ---- 2. like-for-like month comparison per category ----
    final thisMonth = <String, double>{};
    final prevSame = <String, double>{};
    for (final r in rows) {
      final d = r.date;
      if (d.year == now.year && d.month == now.month) {
        thisMonth[r.category] = (thisMonth[r.category] ?? 0) + r.amount;
      } else if (d.year == prevMonthStart.year &&
          d.month == prevMonthStart.month &&
          d.day <= now.day) {
        prevSame[r.category] = (prevSame[r.category] ?? 0) + r.amount;
      }
    }
    if (now.day >= 5) {
      final changes = <Insight>[];
      thisMonth.forEach((category, spent) {
        final before = prevSame[category] ?? 0;
        if (before <= 0) return;
        final pct = (spent - before) / before * 100;
        if (pct >= 25) {
          changes.add(
            Insight(
              InsightType.categoryUp,
              name: category,
              value: pct,
              value2: spent,
            ),
          );
        } else if (pct <= -25) {
          changes.add(
            Insight(
              InsightType.categoryDown,
              name: category,
              value: -pct,
              value2: spent,
            ),
          );
        }
      });
      changes.sort(
        (a, b) => (b.value2 * b.value).compareTo(a.value2 * a.value),
      );
      result.addAll(changes.take(2));
    }

    // ---- 3. last 7 days vs the 7 days before ----
    var week = 0.0;
    var weekBefore = 0.0;
    for (final r in rows) {
      final ago = todayDay - r.day;
      if (ago >= 0 && ago <= 6) {
        week += r.amount;
      } else if (ago >= 7 && ago <= 13) {
        weekBefore += r.amount;
      }
    }
    week = roundMoney(week);
    weekBefore = roundMoney(weekBefore);
    if (weekBefore > 0) {
      final pct = (week - weekBefore) / weekBefore * 100;
      if (pct.abs() >= 20) {
        result.add(Insight(InsightType.weekChange, value: pct, value2: week));
      }
    }

    // ---- 4. unusually large recent expense ----
    final history = <String, List<double>>{};
    final recent = <_Row>[];
    for (final r in rows) {
      final ago = todayDay - r.day;
      if (ago >= 0 && ago <= 6 && !r.date.isAfter(now)) recent.add(r);
      if (ago >= 7 && ago <= 97) {
        history.putIfAbsent(r.category, () => []).add(r.amount);
      }
    }
    Insight? unusual;
    for (final r in recent) {
      final samples = history[r.category];
      if (samples == null || samples.length < 5) continue;
      final mean = samples.reduce((a, b) => a + b) / samples.length;
      final variance =
          samples.map((x) => (x - mean) * (x - mean)).reduce((a, b) => a + b) /
          samples.length;
      final limit = mean + 2 * sqrt(variance);
      if (r.amount > limit && r.amount > mean * 1.5) {
        if (unusual == null || r.amount > unusual.value) {
          unusual = Insight(
            InsightType.unusualExpense,
            name: r.title,
            value: r.amount,
            value2: roundMoney(mean),
          );
        }
      }
    }
    if (unusual != null) result.add(unusual);

    // ---- 5. top category, savings rate, no-spend days (this month) ----
    final monthTotal = sumMoney(thisMonth.values);
    if (monthTotal > 0) {
      final top = thisMonth.entries.reduce(
        (a, b) => a.value >= b.value ? a : b,
      );
      final share = top.value / monthTotal * 100;
      if (share >= 30 && thisMonth.length > 1) {
        result.add(
          Insight(InsightType.topCategory, name: top.key, value: share),
        );
      }
    }
    if (income > 0) {
      result.add(
        Insight(
          InsightType.savingsRate,
          value: (income - monthTotal) / income * 100,
        ),
      );
    }
    final spendDays = <int>{
      for (final r in rows)
        if (r.date.year == now.year && r.date.month == now.month) r.date.day,
    };
    final noSpend = now.day - spendDays.length;
    // Only when the person tracks spending at all this month; an empty
    // ledger is not "20 days without spending".
    if (spendDays.isNotEmpty && noSpend >= 3 && now.day >= 7) {
      result.add(Insight(InsightType.noSpendDays, count: noSpend));
    }

    return result;
  }
}
