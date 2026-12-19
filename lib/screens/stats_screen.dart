import 'dart:ui'; // For the blurred app bar

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../logic/money.dart';
import '../models/stats_filter.dart';
import '../providers/expense_provider.dart';
import '../widgets/home/dashboard_cards.dart';
import '../widgets/stats/insights_card.dart';
import '../widgets/stats/trend_chart.dart';
import '../widgets/stats/wallet_trend_card.dart';
import 'category_transactions_screen.dart';
import 'reports_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  bool _showExpense = true;
  bool _showAllCategories = false;

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'Food':
        return const Color(0xFFFF9500);
      case 'Transport':
        return const Color(0xFF007AFF);
      case 'Shopping':
        return const Color(0xFFAF52DE);
      case 'Bills':
        return const Color(0xFFFF3B30);
      case 'Entertainment':
        return const Color(0xFF5856D6);
      case 'Salary':
        return const Color(0xFF34C759);
      case 'Gift':
        return const Color(0xFFFF2D55);
      case 'Investment':
        return const Color(0xFF5AC8FA);
      default:
        // Other / custom categories: a stable colour from the name, so two
        // different categories never look the same grey.
        const palette = [
          Color(0xFF30B0C7),
          Color(0xFFA2845E),
          Color(0xFF32ADE6),
          Color(0xFFFF6482),
          Color(0xFF64D2FF),
          Color(0xFFBF5AF2),
          Color(0xFF63E6BE),
          Color(0xFFFFD60A),
        ];
        var h = 0;
        for (final c in category.codeUnits) {
          h = (h * 31 + c) & 0x7fffffff;
        }
        return palette[h % palette.length];
    }
  }

  Color _cardColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF1C1C1E)
      : Colors.white;

  Future<void> _pickRange(
    BuildContext context,
    ExpenseProvider provider,
  ) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: provider.statsDateRange,
    );
    if (picked != null) {
      provider.setStatsFilterMode(StatsFilter.customRange, customRange: picked);
    }
  }

  // ---------------------------------------------------------------
  // 1. The period, always visible (it used to hide behind the title)
  // ---------------------------------------------------------------
  Widget _periodChips(BuildContext context, ExpenseProvider provider) {
    final mode = provider.statsFilterMode;
    final scheme = Theme.of(context).colorScheme;

    Widget chip(String label, bool selected, VoidCallback onTap) {
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: scheme.primary,
          labelStyle: TextStyle(
            color: selected ? scheme.onPrimary : null,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
          onSelected: (_) => onTap(),
        ),
      );
    }

    final range = provider.statsDateRange;
    final customLabel = mode == StatsFilter.customRange && range != null
        ? '${DateFormat('MMM dd').format(range.start)} - '
              '${DateFormat('MMM dd').format(range.end)}'
        : provider.t('Custom Range');

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          chip(
            provider.t('This Month'),
            mode == StatsFilter.thisMonth,
            () => provider.setStatsFilterMode(StatsFilter.thisMonth),
          ),
          chip(
            provider.t('Last 30 Days'),
            mode == StatsFilter.last30Days,
            () => provider.setStatsFilterMode(StatsFilter.last30Days),
          ),
          chip(
            provider.t('Budget Cycle'),
            mode == StatsFilter.budgetCycle,
            () => provider.setStatsFilterMode(StatsFilter.budgetCycle),
          ),
          chip(
            provider.t('All Time'),
            mode == StatsFilter.allTime,
            () => provider.setStatsFilterMode(StatsFilter.allTime),
          ),
          chip(
            customLabel,
            mode == StatsFilter.customRange,
            () => _pickRange(context, provider),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // 2. Income, expense and what is left, with the previous period
  // ---------------------------------------------------------------
  Widget _summaryCard(BuildContext context, ExpenseProvider provider) {
    final format = provider.moneyFormat;
    final income = provider.statsTotalIncome;
    final expense = provider.statsTotalExpense;
    final net = roundMoney(income - expense);
    final previous = provider.statsPreviousExpense;

    String? comparison;
    if (previous != null && previous > 0 && expense > 0) {
      final pct = ((expense - previous) / previous * 100).round().abs();
      if (pct > 0) {
        comparison = provider.tf(
          expense < previous
              ? 'Spending is {pct}% less than the previous period'
              : 'Spending is {pct}% more than the previous period',
          {'pct': '$pct'},
        );
      }
    }

    Widget figure(
      String label,
      double value,
      Color? color,
      CrossAxisAlignment a,
    ) {
      return Column(
        crossAxisAlignment: a,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 2),
          Text(
            format.format(value),
            style: TextStyle(
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              figure(
                provider.t('Income'),
                income,
                const Color(0xFF34C759),
                CrossAxisAlignment.start,
              ),
              figure(
                provider.t('Expense'),
                expense,
                const Color(0xFFFF3B30),
                CrossAxisAlignment.center,
              ),
              figure(
                provider.t('Net'),
                net,
                net < 0 ? const Color(0xFFFF3B30) : null,
                CrossAxisAlignment.end,
              ),
            ],
          ),
          if (comparison != null) ...[
            const SizedBox(height: 10),
            Text(
              comparison,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // 3. Where the money goes: biggest first, the top 5 unless expanded
  // ---------------------------------------------------------------
  Widget _categorySection(BuildContext context, ExpenseProvider provider) {
    final format = provider.moneyFormat;
    final data = provider.getStatsCategoryData(_showExpense);
    final total = _showExpense
        ? provider.statsTotalExpense
        : provider.statsTotalIncome;
    final entries = data.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final shown = _showAllCategories ? entries : entries.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: provider.t('Categories'),
          actionLabel: entries.length > 5
              ? provider.t(_showAllCategories ? 'Show less' : 'See all')
              : null,
          onAction: entries.length > 5
              ? () => setState(() => _showAllCategories = !_showAllCategories)
              : null,
        ),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _cardColor(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: CupertinoSlidingSegmentedControl<bool>(
            groupValue: _showExpense,
            children: {
              true: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(provider.t('Expense')),
              ),
              false: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(provider.t('Income')),
              ),
            },
            onValueChanged: (val) => setState(() {
              _showExpense = val!;
              _showAllCategories = false;
            }),
          ),
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                provider.t('No transactions found.'),
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: _cardColor(context),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                for (final entry in shown)
                  _categoryRow(context, provider, format, entry, total),
              ],
            ),
          ),
      ],
    );
  }

  Widget _categoryRow(
    BuildContext context,
    ExpenseProvider provider,
    dynamic format,
    MapEntry<String, double> entry,
    double total,
  ) {
    final share = total <= 0 ? 0.0 : entry.value / total;
    final color = _getCategoryColor(entry.key);
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (context) => CategoryTransactionsScreen(
            categoryName: entry.key,
            isExpense: _showExpense,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    provider.t(entry.key),
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                Text(
                  format.format(entry.value),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 44,
                  child: Text(
                    '${(share * 100).toStringAsFixed(0)}%',
                    textAlign: TextAlign.end,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            UsageBar(ratio: share, color: color, height: 5),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  // 4. Net worth as a sum: money in wallets + owed to me - I owe
  // ---------------------------------------------------------------
  Widget _netWorthCard(BuildContext context, ExpenseProvider provider) {
    final format = provider.moneyFormat;
    Widget line(String label, String value, {Color? color, bool bold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.grey)),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                fontSize: bold ? 17 : 14,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          line(provider.t('In wallets'), format.format(provider.totalBalance)),
          line(
            provider.t('Owed to Me'),
            '+ ${format.format(provider.activeOwedToMe)}',
            color: const Color(0xFF34C759),
          ),
          line(
            provider.t('I Owe'),
            '- ${format.format(provider.activeIOwe)}',
            color: const Color(0xFFFF3B30),
          ),
          const Divider(height: 20),
          line(
            provider.t('Net Worth'),
            format.format(provider.netWorth),
            bold: true,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<ExpenseProvider>(
      builder: (context, provider, child) {
        return CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: Colors.transparent,
              elevation: 0,
              flexibleSpace: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 25.0, sigmaY: 25.0),
                  child: Container(
                    color: isDark
                        ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                        : const Color(0xFFEBF4FF).withValues(alpha: 0.6),
                  ),
                ),
              ),
              centerTitle: true,
              title: Text(
                provider.t('Statistics'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _periodChips(context, provider),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _summaryCard(context, provider),
                          const SizedBox(height: 12),
                          // The two most useful observations, in plain words.
                          InsightsCard(
                            provider: provider,
                            showNetWorth: false,
                            limit: 2,
                          ),
                          _categorySection(context, provider),
                          SectionHeader(title: provider.t('Trends')),
                          TrendChart(
                            data: provider.monthlyTrend(months: 6),
                            title:
                                '${provider.t('Trend')} • '
                                '${provider.t('Last 6 Months')}',
                            incomeLabel: provider.t('Income'),
                            expenseLabel: provider.t('Expense'),
                          ),
                          SectionHeader(title: provider.t('Net Worth')),
                          _netWorthCard(context, provider),
                          const SizedBox(height: 12),
                          WalletTrendCard(provider: provider),
                          const SizedBox(height: 12),
                          Card(
                            margin: EdgeInsets.zero,
                            child: Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                leading: const Icon(
                                  CupertinoIcons.doc_chart_fill,
                                ),
                                title: Text(provider.t('Reports')),
                                subtitle: Text(
                                  provider.t(
                                    'Weekly, monthly and yearly summaries',
                                  ),
                                ),
                                trailing: const Icon(
                                  CupertinoIcons.chevron_right,
                                  size: 16,
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  CupertinoPageRoute<void>(
                                    builder: (context) => const ReportsScreen(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ).animate().fade(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
