import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../services/pdf_service.dart';
import '../logic/money.dart';
import '../widgets/budget/budget_components.dart';
import '../widgets/goals/savings_plan_card.dart';
import '../widgets/home/dashboard_cards.dart';
import 'category_budgets_screen.dart';
import 'goals_screen.dart';
import 'recurring_screen.dart';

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
          // 1. One number: what can I spend per day?
          DailyAllowanceCard(provider: provider),

          // 2. Where the money goes (replaces the 10-line "math" list)
          SectionHeader(title: provider.t('Where your money goes')),
          _buildMoneySplit(provider, format),
          if (provider.goals.isNotEmpty) ...[
            const SizedBox(height: 12),
            SavingsPlanCard(provider: provider),
          ],

          // 3. The other planning tools, so people can find them
          SectionHeader(title: provider.t('Plan your money')),
          DashCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _navRow(
                  CupertinoIcons.chart_bar_alt_fill,
                  Colors.blue,
                  provider.t('Category Budgets'),
                  provider.t('Limit spending in each category'),
                  () => _open(const CategoryBudgetsScreen()),
                ),
                const Divider(height: 0, indent: 70),
                _navRow(
                  CupertinoIcons.flag_fill,
                  Colors.orange,
                  provider.t('Savings Goals'),
                  provider.t('Save for what you want'),
                  () => _open(const GoalsScreen()),
                ),
                const Divider(height: 0, indent: 70),
                _navRow(
                  CupertinoIcons.repeat,
                  Colors.purple,
                  provider.t('Recurring'),
                  provider.t('Bills and income that repeat'),
                  () => _open(const RecurringScreen()),
                ),
              ],
            ),
          ),

          // 4. Settings (rarely changed)
          SectionHeader(title: provider.t('Budget settings')),
          _buildSettings(provider),

          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => PdfService.exportBudgetReport(provider),
            icon: const Icon(CupertinoIcons.doc_text_fill),
            label: Text(
              provider.t('Export PDF'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _open(Widget screen) {
    Navigator.push(context, CupertinoPageRoute<void>(builder: (_) => screen));
  }

  // ---------------------------------------------------------------
  // "Where your money goes": one bar + three plain lines
  // ---------------------------------------------------------------
  Widget _buildMoneySplit(ExpenseProvider provider, dynamic format) {
    final income = provider.realCurrentMonthIncome;
    final carried = provider.realRollover;
    final saved = provider.lockedSavings;
    final spent = provider.realCurrentMonthExpense;
    final free = provider.realRemainingBalance > 0
        ? provider.realRemainingBalance
        : 0.0;
    final total = saved + spent + free;

    Widget segment(double value, Color color) {
      final flex = total <= 0 ? 0 : (value / total * 1000).round();
      if (flex <= 0) return const SizedBox.shrink();
      return Expanded(
        flex: flex,
        child: Container(color: color),
      );
    }

    return DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line(
            provider.t('Income this month'),
            format.format(income),
            null,
            bold: true,
          ),
          if (carried != 0) ...[
            const SizedBox(height: 8),
            _line(
              provider.t(
                carried > 0
                    ? 'Left over from last month'
                    : 'Overspent last month',
              ),
              format.format(carried),
              carried > 0 ? Colors.green : Colors.red,
            ),
          ],
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: total <= 0
                  ? Container(color: Colors.grey.withValues(alpha: 0.25))
                  : Row(
                      children: [
                        segment(saved, Colors.blue),
                        segment(spent, Colors.redAccent),
                        segment(free, Colors.green),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          _legend(
            Colors.blue,
            provider.t('Saved for you'),
            format.format(saved),
          ),
          const SizedBox(height: 10),
          _legend(Colors.redAccent, provider.t('Spent'), format.format(spent)),
          const SizedBox(height: 10),
          _legend(
            Colors.green,
            provider.t('Still free to spend'),
            format.format(provider.realRemainingBalance),
          ),
          const Divider(height: 28),
          _line(
            provider.t('Today Spent'),
            format.format(provider.todayExpense),
            null,
          ),
        ],
      ),
    );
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

  Widget _legend(Color color, String label, String value) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
        Text(
          value,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
