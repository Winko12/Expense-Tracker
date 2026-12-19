import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../services/pdf_service.dart';
import '../logic/money.dart';
import '../models/recurring_item.dart';
import '../widgets/goals/savings_plan_card.dart';
import '../widgets/home/dashboard_cards.dart';
import 'category_budgets_screen.dart';
import 'goals_screen.dart';
import 'recurring_screen.dart';
import '../theme/app_colors.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  late TextEditingController _savingsController;
  late TextEditingController _daysController;

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<ExpenseProvider>(context, listen: false);
    _savingsController = TextEditingController(
      text: provider.savingsValue == 0
          ? ''
          : provider.savingsValue.toStringAsFixed(0),
    );
    _daysController = TextEditingController(
      text: provider.hasCustomDays ? provider.budgetDuration.toString() : '',
    );
  }

  @override
  void dispose() {
    _savingsController.dispose();
    _daysController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);
    final format = provider.moneyFormat;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 20,
        left: 16,
        right: 16,
        bottom: 32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // This cycle, so every number below has a time frame.
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              '${DateFormat('MMM dd').format(provider.budgetStartDate)} – '
              '${DateFormat('MMM dd').format(provider.budgetEndDate)}',
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
          ),

          // 1. One number: what can I spend per day?
          _buildHero(provider, format),

          // 2. Where the money goes (adds up to what is left)
          SectionHeader(title: provider.t('Where your money goes')),
          _buildMoneySplit(provider, format),
          if (provider.goals.isNotEmpty) ...[
            const SizedBox(height: 12),
            SavingsPlanCard(provider: provider),
          ],

          // 3. Limits per category
          ..._buildCategoryBudgets(provider, format),

          // 4. Bills that are coming
          ..._buildComingUp(provider, format),

          // 5. Other planning tools and the (rarely changed) cycle settings
          SectionHeader(title: provider.t('Plan your money')),
          DashCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _navRow(
                  CupertinoIcons.flag_fill,
                  AppColors.accent,
                  provider.t('Savings Goals'),
                  _goalsSubtitle(provider),
                  () => _open(const GoalsScreen()),
                ),
                const Divider(height: 0, indent: 70),
                _navRow(
                  CupertinoIcons.repeat,
                  AppColors.accent,
                  provider.t('Recurring'),
                  provider.t('Bills and income that repeat'),
                  () => _open(const RecurringScreen()),
                ),
                const Divider(height: 0, indent: 70),
                _navRow(
                  CupertinoIcons.calendar,
                  AppColors.accent,
                  provider.t('Cycle and savings rule'),
                  '${DateFormat('MMM dd').format(provider.budgetStartDate)} – '
                  '${DateFormat('MMM dd').format(provider.budgetEndDate)}',
                  _openCycleSheet,
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => PdfService.exportBudgetReport(provider),
            icon: const Icon(CupertinoIcons.doc_text, size: 18),
            label: Text(provider.t('Export PDF')),
          ),
        ],
      ),
    );
  }

  void _open(Widget screen) {
    Navigator.push(context, CupertinoPageRoute<void>(builder: (_) => screen));
  }

  void _openCycleSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Consumer<ExpenseProvider>(
        builder: (ctx, p, _) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: _buildSettings(p),
        ),
      ),
    );
  }

  String _goalsSubtitle(ExpenseProvider provider) {
    if (provider.goals.isEmpty) return provider.t('Save for what you want');
    final g = provider.goals.first;
    final percent = g.targetAmount <= 0
        ? 0
        : (g.savedAmount / g.targetAmount * 100).round();
    return '${g.name} · $percent%';
  }

  // ---------------------------------------------------------------
  // Hero: what can be spent per day
  // ---------------------------------------------------------------
  Widget _buildHero(ExpenseProvider provider, dynamic format) {
    final scheme = Theme.of(context).colorScheme;
    final isSafe = provider.realRemainingBalance > 0;
    final bg = isSafe ? scheme.primary : AppColors.negative;
    final fg = isSafe ? scheme.onPrimary : Colors.white;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            provider.t(isSafe ? 'You can safely spend' : 'Overspent!'),
            style: TextStyle(color: fg.withValues(alpha: 0.9), fontSize: 14),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  format.format(provider.safeDailyLimit),
                  style: TextStyle(
                    color: fg,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                provider.t('per day'),
                style: TextStyle(
                  color: fg.withValues(alpha: 0.9),
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isSafe
                ? provider.tf('{amount} left for {days} days', {
                    'amount': format.format(provider.realRemainingBalance),
                    'days': '${provider.effectiveRemainingDays}',
                  })
                : provider.t('You have spent more than you had this month'),
            style: TextStyle(color: fg.withValues(alpha: 0.9), fontSize: 13),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // "Where your money goes": the sum that gives what is left
  //   carried over + income (+/- lent or borrowed) - saved - spent = left
  // ---------------------------------------------------------------
  Widget _buildMoneySplit(ExpenseProvider provider, dynamic format) {
    final income = provider.realCurrentMonthIncome;
    final carried = provider.realRollover;
    final other = provider.realCurrentMonthOther;
    final saved = provider.lockedSavings;
    final spent = provider.realCurrentMonthExpense;
    final left = provider.realRemainingBalance;
    final free = left > 0 ? left : 0.0;
    final total = saved + spent + free;

    Widget segment(double value, Color color) {
      final flex = total <= 0 ? 0 : (value / total * 1000).round();
      if (flex <= 0) return const SizedBox.shrink();
      return Expanded(
        flex: flex,
        child: Container(color: color),
      );
    }

    String signed(double v) =>
        v >= 0 ? '+ ${format.format(v)}' : '− ${format.format(-v)}';
    String minus(double v) => '− ${format.format(v)}';

    return DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (carried != 0) ...[
            _line(
              provider.t(
                carried > 0
                    ? 'Left over from last month'
                    : 'Overspent last month',
              ),
              signed(carried),
              carried > 0 ? AppColors.positive : AppColors.negative,
            ),
            const SizedBox(height: 8),
          ],
          _line(
            provider.t('Income this month'),
            signed(income),
            AppColors.positive,
          ),
          if (other != 0) ...[
            const SizedBox(height: 8),
            _line(
              provider.t('Lent and borrowed'),
              signed(other),
              other > 0 ? AppColors.positive : AppColors.negative,
            ),
          ],
          const SizedBox(height: 8),
          _line(provider.t('Saved for you'), minus(saved), AppColors.accent),
          const SizedBox(height: 8),
          _line(provider.t('Spent'), minus(spent), AppColors.negative),
          const Divider(height: 24),
          _line(
            provider.t('Still free to spend'),
            '= ${format.format(left)}',
            left >= 0 ? null : AppColors.negative,
            bold: true,
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 12,
              child: total <= 0
                  ? Container(color: Colors.grey.withValues(alpha: 0.25))
                  : Row(
                      children: [
                        segment(saved, AppColors.accent),
                        segment(spent, AppColors.negative),
                        segment(free, AppColors.positive),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Category limits: the ones closest to (or over) the limit first
  // ---------------------------------------------------------------
  List<Widget> _buildCategoryBudgets(ExpenseProvider provider, dynamic format) {
    double ratio(String c) {
      final avail = provider.categoryAvailable(c);
      final spent = provider.categorySpent(c);
      return avail <= 0 ? (spent > 0 ? 9.0 : 0.0) : spent / avail;
    }

    final categories = [
      for (final e in provider.categoryBudgets.entries)
        if (e.value > 0) e.key,
    ]..sort((a, b) => ratio(b).compareTo(ratio(a)));

    return [
      SectionHeader(
        title: provider.t('Category Budgets'),
        actionLabel: provider.t('Edit'),
        onAction: () => _open(const CategoryBudgetsScreen()),
      ),
      if (categories.isEmpty)
        DashCard(
          padding: EdgeInsets.zero,
          child: _navRow(
            CupertinoIcons.chart_bar_alt_fill,
            AppColors.accent,
            provider.t('Category Budgets'),
            provider.t('Limit spending in each category'),
            () => _open(const CategoryBudgetsScreen()),
          ),
        )
      else
        DashCard(
          child: Column(
            children: [
              for (final c in categories.take(3))
                _budgetBar(provider, format, c),
            ],
          ),
        ),
    ];
  }

  Widget _budgetBar(ExpenseProvider provider, dynamic format, String category) {
    final spent = provider.categorySpent(category);
    final avail = provider.categoryAvailable(category);
    final over = spent > avail;
    final value = avail <= 0
        ? (spent > 0 ? 1.0 : 0.0)
        : (spent / avail).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  provider.t(category),
                  style: const TextStyle(fontSize: 14),
                ),
              ),
              Text(
                '${format.format(spent)} / ${format.format(avail)}',
                style: TextStyle(
                  fontSize: 13,
                  color: over ? AppColors.negative : Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: value,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            color: over
                ? AppColors.negative
                : Theme.of(context).colorScheme.primary,
            backgroundColor: Colors.grey.withValues(alpha: 0.2),
          ),
          if (over)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                provider.tf('Over by {amount}', {
                  'amount': format.format(roundMoney(spent - avail)),
                }),
                style: const TextStyle(fontSize: 12, color: AppColors.negative),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Coming up: the next repeating bills (not taken off "free to spend")
  // ---------------------------------------------------------------
  List<Widget> _buildComingUp(ExpenseProvider provider, dynamic format) {
    final upcoming = <MapEntry<RecurringItem, DateTime>>[
      for (final r in provider.recurringItems)
        if (r.isActive && r.isExpense)
          MapEntry(r, provider.nextOccurrenceOf(r)),
    ]..sort((a, b) => a.value.compareTo(b.value));
    if (upcoming.isEmpty) return const [];
    return [
      SectionHeader(
        title: provider.t('Coming up'),
        actionLabel: provider.t('Edit'),
        onAction: () => _open(const RecurringScreen()),
      ),
      DashCard(
        child: Column(
          children: [
            for (final e in upcoming.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.key.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            DateFormat('MMM dd').format(e.value),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '− ${format.format(e.key.amount)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.negative,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _line(String label, String value, Color? color, {bool bold = false}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _navRow(
    IconData icon,
    Color color,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 13)),
        trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
      ),
    );
  }

  // ---------------------------------------------------------------
  // Settings: savings rule, cycle start, cycle length
  // ---------------------------------------------------------------
  Widget _buildSettings(ExpenseProvider provider) {
    return DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            provider.t('Savings Goal'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            provider.t(
              'Money you set aside first. It is not counted in what you can spend.',
            ),
            style: const TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              CupertinoSlidingSegmentedControl<bool>(
                groupValue: provider.isSavingsPercentage,
                children: {
                  true: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(provider.t('Percentage')),
                  ),
                  false: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(provider.t('Amount')),
                  ),
                },
                onValueChanged: (val) {
                  provider.updateSavings(
                    parseAmount(_savingsController.text) ?? 0,
                    val!,
                  );
                },
              ),
              const SizedBox(width: 15),
              Expanded(
                child: CupertinoTextField(
                  controller: _savingsController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  placeholder: '0',
                  textAlign: TextAlign.right,
                  prefix: Padding(
                    padding: const EdgeInsets.only(left: 8.0),
                    child: Text(
                      provider.isSavingsPercentage
                          ? '%'
                          : provider.currencySymbol,
                      style: const TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  ),
                  onChanged: (val) => provider.updateSavings(
                    parseAmount(val) ?? 0,
                    provider.isSavingsPercentage,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 32),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider.t('Start Date'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      provider.t(
                        'The day your month starts, for example payday',
                      ),
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: provider.budgetStartDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2050),
                  );
                  if (picked != null) {
                    provider.updateBudgetCycle(startDate: picked);
                  }
                },
                child: Text(
                  DateFormat('MMM dd, yyyy').format(provider.budgetStartDate),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const Divider(height: 32),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider.t('Cycle Length'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      provider.tf(
                        'How many days your budget lasts ({days} days left)',
                        {'days': '${provider.effectiveRemainingDays}'},
                      ),
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 70,
                child: CupertinoTextField(
                  controller: _daysController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.right,
                  placeholder: '30',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  onChanged: (val) {
                    final days = int.tryParse(val);
                    if (days != null && days > 0) {
                      provider.updateBudgetCycle(durationDays: days);
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
