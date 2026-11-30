import 'dart:math';

import '../models/transaction.dart';
import 'budget_math.dart';
import 'money.dart';

enum ReportPeriod { week, month, year }

class CategoryTotal {
  final String name;
  final double amount;
  final double share; // 0..100 of the period's expenses
  const CategoryTotal(this.name, this.amount, this.share);
}

class ExpenseRow {
  final String title;
  final String category;
  final double amount;
  final DateTime date;
  const ExpenseRow(this.title, this.category, this.amount, this.date);
}

class WalletTotal {
  final String name;
  final double income;
  final double expense;
  const WalletTotal(this.name, this.income, this.expense);
}

/// One bar of the chart: a day (week / month) or a month (year).
class SeriesPoint {
  final DateTime start;
  final double income;
  final double expense;
  const SeriesPoint(this.start, this.income, this.expense);
}

class PeriodReport {
  final ReportPeriod period;
  final DateTime start;
  final DateTime end;
  final double income;
  final double expense;
  final double prevIncome;
  final double prevExpense;
  final List<CategoryTotal> categories;
  final List<ExpenseRow> topExpenses;
  final List<WalletTotal> wallets;
  final List<SeriesPoint> series;
  final int elapsedDays;
  final int noSpendDays;
  final SeriesPoint? biggest;
  final int transactionCount;

  const PeriodReport({
    required this.period,
    required this.start,
    required this.end,
    required this.income,
    required this.expense,
    required this.prevIncome,
    required this.prevExpense,
    required this.categories,
    required this.topExpenses,
    required this.wallets,
    required this.series,
    required this.elapsedDays,
    required this.noSpendDays,
    required this.biggest,
    required this.transactionCount,
  });

  double get net => roundMoney(income - expense);

  /// (income - expense) / income in %, or null without income.
  double? get savingsRate =>
      income > 0 ? (income - expense) / income * 100 : null;

  double? get expenseChangePct =>
      prevExpense > 0 ? (expense - prevExpense) / prevExpense * 100 : null;

  double? get incomeChangePct =>
      prevIncome > 0 ? (income - prevIncome) / prevIncome * 100 : null;

  double get averagePerDay =>
      elapsedDays > 0 ? roundMoney(expense / elapsedDays) : 0;

  bool get isEmpty => transactionCount == 0;
}

/// Builds weekly / monthly / yearly reports. Pure Dart.
class ReportMath {
  const ReportMath._();

  /// Weeks start on Monday.
  static DateTime periodStart(ReportPeriod p, DateTime anchor) {
    switch (p) {
      case ReportPeriod.week:
        return DateTime(
          anchor.year,
          anchor.month,
          anchor.day - (anchor.weekday - 1),
        );
      case ReportPeriod.month:
        return DateTime(anchor.year, anchor.month, 1);
      case ReportPeriod.year:
        return DateTime(anchor.year, 1, 1);
    }
  }

  static DateTime periodEnd(ReportPeriod p, DateTime anchor) {
    final s = periodStart(p, anchor);
    switch (p) {
      case ReportPeriod.week:
        return DateTime(s.year, s.month, s.day + 6);
      case ReportPeriod.month:
        return DateTime(s.year, s.month + 1, 0);
      case ReportPeriod.year:
        return DateTime(s.year, 12, 31);
    }
  }

  /// Moves the anchor by [steps] periods (negative = earlier).
  static DateTime shift(ReportPeriod p, DateTime anchor, int steps) {
    switch (p) {
      case ReportPeriod.week:
        return DateTime(anchor.year, anchor.month, anchor.day + 7 * steps);
      case ReportPeriod.month:
        return BudgetMath.addMonths(
          DateTime(anchor.year, anchor.month, 1),
          steps,
        );
      case ReportPeriod.year:
        return DateTime(anchor.year + steps, 1, 1);
    }
  }

  static PeriodReport build({
    required List<Transaction> transactions,
    required ReportPeriod period,
    required DateTime anchor,
    required DateTime now,
  }) {
    final start = periodStart(period, anchor);
    final end = periodEnd(period, anchor);
    final prevAnchor = shift(period, anchor, -1);
    final prevStart = periodStart(period, prevAnchor);
    final prevEnd = periodEnd(period, prevAnchor);

    final startKey = BudgetMath.dayKey(start);
    final endKey = BudgetMath.dayKey(end);
    final prevStartKey = BudgetMath.dayKey(prevStart);
    final prevEndKey = BudgetMath.dayKey(prevEnd);

    final startDay = BudgetMath.epochDay(start);
    final totalDays = BudgetMath.epochDay(end) - startDay + 1;
    final slots = period == ReportPeriod.year ? 12 : totalDays;
    final inc = List<double>.filled(slots, 0.0);
    final exp = List<double>.filled(slots, 0.0);

    var income = 0.0, expense = 0.0, prevIncome = 0.0, prevExpense = 0.0;
    var count = 0;
    final byCategory = <String, double>{};
    final byWallet = <String, List<double>>{};
    final expenses = <ExpenseRow>[];

    for (final tx in transactions) {
      if (tx.isTransfer) continue;
      final key = BudgetMath.dayKey(tx.date);
      if (key >= prevStartKey && key <= prevEndKey) {
        if (tx.isExpense) {
          prevExpense += tx.amount;
        } else {
          prevIncome += tx.amount;
        }
        continue;
      }
      if (key < startKey || key > endKey) continue;
      count++;
      final slot = period == ReportPeriod.year
          ? tx.date.month - 1
          : BudgetMath.epochDay(tx.date) - startDay;
      final w = byWallet.putIfAbsent(tx.paymentMethod, () => [0.0, 0.0]);
      if (tx.isExpense) {
        expense += tx.amount;
        exp[slot] += tx.amount;
        w[1] += tx.amount;
        byCategory[tx.category] = (byCategory[tx.category] ?? 0) + tx.amount;
        expenses.add(ExpenseRow(tx.title, tx.category, tx.amount, tx.date));
      } else {
        income += tx.amount;
        inc[slot] += tx.amount;
        w[0] += tx.amount;
      }
    }
    income = roundMoney(income);
    expense = roundMoney(expense);

    final categories = [
      for (final e in byCategory.entries)
        CategoryTotal(
          e.key,
          roundMoney(e.value),
          expense > 0 ? e.value / expense * 100 : 0,
        ),
    ]..sort((a, b) => b.amount.compareTo(a.amount));

    expenses.sort((a, b) => b.amount.compareTo(a.amount));
    final wallets = [
      for (final e in byWallet.entries)
        WalletTotal(e.key, roundMoney(e.value[0]), roundMoney(e.value[1])),
    ]..sort((a, b) => b.expense.compareTo(a.expense));

    final series = <SeriesPoint>[
      for (var i = 0; i < slots; i++)
        SeriesPoint(
          period == ReportPeriod.year
              ? DateTime(start.year, i + 1, 1)
              : DateTime(start.year, start.month, start.day + i),
          roundMoney(inc[i]),
          roundMoney(exp[i]),
        ),
    ];

    final todayDay = BudgetMath.epochDay(now);
    final elapsed = max(0, min(totalDays, todayDay - startDay + 1));
    var noSpend = 0;
    if (period != ReportPeriod.year) {
      for (var i = 0; i < elapsed; i++) {
        if (exp[i] == 0) noSpend++;
      }
    }
    SeriesPoint? biggest;
    for (final p in series) {
      if (p.expense > 0 && (biggest == null || p.expense > biggest.expense)) {
        biggest = p;
      }
    }

    return PeriodReport(
      period: period,
      start: start,
      end: end,
      income: income,
      expense: expense,
      prevIncome: roundMoney(prevIncome),
      prevExpense: roundMoney(prevExpense),
      categories: categories,
      topExpenses: expenses.take(5).toList(),
      wallets: wallets,
      series: series,
      elapsedDays: elapsed,
      noSpendDays: noSpend,
      biggest: biggest,
      transactionCount: count,
    );
  }
}
