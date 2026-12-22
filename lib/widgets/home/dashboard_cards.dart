import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../providers/expense_provider.dart';
import '../../screens/add_transaction_screen.dart';
import '../../screens/category_budgets_screen.dart';
import '../../screens/goals_screen.dart';
import '../../screens/main_screen.dart';
import '../../screens/recurring_screen.dart';
import '../../screens/templates_screen.dart';
import '../common/transfer_bottom_sheet.dart';
import '../../theme/app_colors.dart';

const Color _green = AppColors.positive;
const Color _accent = AppColors.accent;
const Color _red = AppColors.negative;
const Color _blue = AppColors.accent;

/// Colour for "how much of a limit is used".
Color usageColor(double ratio) {
  if (ratio >= 1) return _red;
  if (ratio >= 0.8) return _accent;
  return _green;
}

/// The plain rounded card every dashboard section sits in.
class DashCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const DashCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = Material(
      color: AppColors.cardOf(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.forDark(isDark).line),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: double.infinity,
        child: Padding(padding: padding, child: child),
      ),
    );
    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
  }
}

/// Section title with an optional "See All" link on the right.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
          ),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A thin rounded progress bar.
class UsageBar extends StatelessWidget {
  final double ratio;
  final Color color;
  final double height;
  final Color? trackColor;

  const UsageBar({
    super.key,
    required this.ratio,
    required this.color,
    this.height = 8,
    this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final double safe = ratio.isNaN ? 0.0 : ratio.clamp(0.0, 1.0).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: safe,
        minHeight: height,
        color: color,
        backgroundColor: trackColor ?? Colors.grey.withValues(alpha: 0.25),
      ),
    );
  }
}

// =====================================================================
// 1. HERO: "how much can I spend per day"
// =====================================================================
class SafeToSpendCard extends StatelessWidget {
  final ExpenseProvider provider;
  const SafeToSpendCard({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final f = provider.moneyFormat;
    final remaining = provider.realRemainingBalance;
    final daily = provider.safeDailyLimit;
    final days = provider.effectiveRemainingDays;
    final budgetBase = provider.spendableIncome;
    final used = budgetBase > 0
        ? provider.realCurrentMonthExpense / budgetBase
        : (provider.realCurrentMonthExpense > 0 ? 1.0 : 0.0);
    final overspent = remaining <= 0;

    final p = AppColors.of(context);

    final String title = overspent
        ? provider.t('Overspent!')
        : provider.t('You can spend today');

    // No card: the number sits on the page. The progress line is the only
    // place the accent colour shows (red when overspent).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(color: p.muted, fontSize: 14)),
        const SizedBox(height: 4),
        Text(
          f.format(overspent ? 0 : daily),
          style: TextStyle(
            color: overspent ? AppColors.negative : p.text,
            fontSize: 44,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
          ),
        ),
        Text(
          provider.t('per day'),
          style: TextStyle(color: p.muted, fontSize: 14),
        ),
        const SizedBox(height: 16),
        UsageBar(
          ratio: used,
          color: overspent ? AppColors.negative : p.link,
          trackColor: p.line,
          height: 3,
        ),
        const SizedBox(height: 8),
        Text(
          provider.tf('{percent}% of this month\'s money used', {
            'percent': '${(used * 100).clamp(0, 999).round()}',
          }),
          style: TextStyle(color: p.faint, fontSize: 12),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _stat(p, provider.t('Remaining'), f.format(remaining)),
            _stat(p, provider.t('Days Left'), '$days'),
            _stat(
              p,
              provider.t('Today Spent'),
              f.format(provider.todayExpense),
            ),
          ],
        ),
      ],
    );
  }

  Widget _stat(AppPalette p, String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: p.faint, fontSize: 12)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// 2. QUICK ACTIONS
// =====================================================================
class QuickActionsRow extends StatelessWidget {
  final ExpenseProvider provider;
  final bool showTemplates;
  const QuickActionsRow({
    super.key,
    required this.provider,
    this.showTemplates = true,
  });

  void _open(BuildContext context, Widget screen) {
    Navigator.push(
      context,
      CupertinoPageRoute<void>(fullscreenDialog: true, builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _action(
          context,
          CupertinoIcons.arrow_up_right,
          provider.t('Expense'),
          () => _open(
            context,
            const AddTransactionScreen(initialIsExpense: true),
          ),
        ),
        _action(
          context,
          CupertinoIcons.arrow_down_left,
          provider.t('Income'),
          () => _open(
            context,
            const AddTransactionScreen(initialIsExpense: false),
          ),
        ),
        _action(
          context,
          CupertinoIcons.arrow_right_arrow_left,
          provider.t('Transfer'),
          () => showTransferBottomSheet(context, provider),
        ),
        if (showTemplates)
          _action(
            context,
            CupertinoIcons.square_on_square,
            provider.t('Templates'),
            () => Navigator.push(
              context,
              CupertinoPageRoute<void>(builder: (_) => const TemplatesScreen()),
            ),
          ),
      ],
    );
  }

  Widget _action(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    final p = AppColors.of(context);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: p.card,
                border: Border.all(color: p.line),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: p.text, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.muted),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// 3. THIS MONTH
// =====================================================================
class MonthSummaryCard extends StatelessWidget {
  final ExpenseProvider provider;
  const MonthSummaryCard({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final f = provider.moneyFormat;
    final p = AppColors.of(context);
    Widget divider() => Container(
      width: 1,
      height: 36,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: p.line,
    );
    return DashCard(
      onTap: () => MainScreen.tab.value = 3,
      child: Row(
        children: [
          _tile(
            p,
            provider.t('Income'),
            f.format(provider.realCurrentMonthIncome),
            AppColors.positive,
          ),
          divider(),
          _tile(
            p,
            provider.t('Expense'),
            f.format(provider.realCurrentMonthExpense),
            AppColors.negative,
          ),
          divider(),
          _tile(
            p,
            provider.t('Locked Savings'),
            f.format(provider.lockedSavings),
            p.text,
          ),
        ],
      ),
    );
  }

  Widget _tile(AppPalette p, String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: p.faint),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// 4. WALLETS
// =====================================================================
class WalletsStrip extends StatelessWidget {
  final ExpenseProvider provider;
  const WalletsStrip({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final f = provider.moneyFormat;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final wallets = [
      for (final name in provider.activeWallets)
        if (provider.walletBalance(name) != 0) name,
    ];
    if (wallets.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: provider.t('Wallets')),
        SizedBox(
          height: 78,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: wallets.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final name = wallets[i];
              final balance = provider.walletBalance(name);
              return Container(
                constraints: const BoxConstraints(minWidth: 130),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardOf(isDark),
                  border: Border.all(color: AppColors.forDark(isDark).line),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          CupertinoIcons.creditcard_fill,
                          size: 14,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      f.format(balance),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: balance < 0 ? _red : null,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// =====================================================================
// 5. CATEGORY BUDGETS
// =====================================================================
class BudgetWatchCard extends StatelessWidget {
  final ExpenseProvider provider;
  const BudgetWatchCard({super.key, required this.provider});

  void _openBudgets(BuildContext context) {
    Navigator.push(
      context,
      CupertinoPageRoute<void>(builder: (_) => const CategoryBudgetsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = provider.moneyFormat;
    final budgets = provider.categoryBudgets;

    final rows = <MapEntry<String, double>>[
      for (final e in budgets.entries)
        if (e.value > 0)
          MapEntry(e.key, provider.categorySpent(e.key) / e.value),
    ]..sort((a, b) => b.value.compareTo(a.value));
    final top = rows.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: provider.t('Category Budgets'),
          actionLabel: rows.isEmpty ? null : provider.t('See All'),
          onAction: () => _openBudgets(context),
        ),
        if (top.isEmpty)
          DashCard(
            onTap: () => _openBudgets(context),
            child: Row(
              children: [
                const Icon(CupertinoIcons.chart_bar_alt_fill, color: _blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    provider.t('Set a limit for each category to see warnings'),
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                const Icon(CupertinoIcons.chevron_right, size: 16),
              ],
            ),
          )
        else
          DashCard(
            child: Column(
              children: [
                for (var i = 0; i < top.length; i++) ...[
                  if (i > 0) const SizedBox(height: 16),
                  _row(
                    provider.t(top[i].key),
                    f.format(provider.categorySpent(top[i].key)),
                    f.format(budgets[top[i].key] ?? 0),
                    top[i].value,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _row(String name, String spent, String limit, double ratio) {
    final color = usageColor(ratio);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$spent / $limit',
              style: TextStyle(
                fontSize: 13,
                color: ratio >= 1 ? _red : Colors.grey,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        UsageBar(ratio: ratio, color: color),
      ],
    );
  }
}

// =====================================================================
// 6. GOALS
// =====================================================================
class GoalsCard extends StatelessWidget {
  final ExpenseProvider provider;
  const GoalsCard({super.key, required this.provider});

  void _openGoals(BuildContext context) {
    Navigator.push(
      context,
      CupertinoPageRoute<void>(builder: (_) => const GoalsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = provider.moneyFormat;
    final goals = provider.goals.take(2).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: provider.t('Goals'),
          actionLabel: goals.isEmpty ? null : provider.t('See All'),
          onAction: () => _openGoals(context),
        ),
        if (goals.isEmpty)
          DashCard(
            onTap: () => _openGoals(context),
            child: Row(
              children: [
                const Icon(CupertinoIcons.flag_fill, color: _accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    provider.t('Save for something you want. Add a goal'),
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                const Icon(CupertinoIcons.chevron_right, size: 16),
              ],
            ),
          )
        else
          DashCard(
            onTap: () => _openGoals(context),
            child: Column(
              children: [
                for (var i = 0; i < goals.length; i++) ...[
                  if (i > 0) const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          goals[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${f.format(goals[i].savedAmount)} / '
                        '${f.format(goals[i].targetAmount)}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  UsageBar(
                    ratio: goals[i].targetAmount > 0
                        ? goals[i].savedAmount / goals[i].targetAmount
                        : 0,
                    color: _blue,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

// =====================================================================
// 7. DEBTS
// =====================================================================
class DebtsSnapshotCard extends StatelessWidget {
  final ExpenseProvider provider;
  const DebtsSnapshotCard({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final f = provider.moneyFormat;
    final owed = provider.activeOwedToMe;
    final owe = provider.activeIOwe;
    if (owed <= 0 && owe <= 0) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: provider.t('Debts'),
          actionLabel: provider.t('See All'),
          onAction: () => MainScreen.tab.value = 2,
        ),
        DashCard(
          onTap: () => MainScreen.tab.value = 2,
          child: Row(
            children: [
              _col(provider.t('Owed to Me'), f.format(owed), _green),
              Container(
                width: 1,
                height: 36,
                color: Colors.grey.withValues(alpha: 0.3),
              ),
              const SizedBox(width: 16),
              _col(provider.t('I Owe'), f.format(owe), _red),
            ],
          ),
        ),
      ],
    );
  }

  Widget _col(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// 8. "TRY NEXT" (simple mode): one gentle suggestion at a time
// =====================================================================
class TryNextCard extends StatelessWidget {
  final ExpenseProvider provider;
  const TryNextCard({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color color;
    String title;
    String body;
    Widget screen;

    if (provider.categoryBudgets.isEmpty) {
      icon = CupertinoIcons.chart_bar_alt_fill;
      color = _blue;
      title = provider.t('Category Budgets');
      body = provider.t('Set a limit for each category to see warnings');
      screen = const CategoryBudgetsScreen();
    } else if (provider.goals.isEmpty) {
      icon = CupertinoIcons.flag_fill;
      color = _accent;
      title = provider.t('Goals');
      body = provider.t('Save for something you want. Add a goal');
      screen = const GoalsScreen();
    } else if (provider.recurringItems.isEmpty) {
      icon = CupertinoIcons.repeat;
      color = AppColors.accent;
      title = provider.t('Recurring');
      body = provider.t('Bills and income that repeat');
      screen = const RecurringScreen();
    } else {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: provider.t('Try next')),
        DashCard(
          onTap: () => Navigator.push(
            context,
            CupertinoPageRoute<void>(builder: (_) => screen),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const Icon(CupertinoIcons.chevron_right, size: 16),
            ],
          ),
        ),
      ],
    );
  }
}
