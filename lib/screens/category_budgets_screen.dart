import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../logic/money.dart';
import '../logic/money_format.dart';
import '../providers/expense_provider.dart';
import '../services/notification_service.dart';
import '../widgets/help_button.dart';
import '../theme/app_colors.dart';

/// Envelope budgets: a limit per expense category for the current budget
/// cycle. With "Carry over unused" the money left in an envelope moves into
/// the next cycle.
class CategoryBudgetsScreen extends StatelessWidget {
  const CategoryBudgetsScreen({super.key});

  void _editLimit(
    BuildContext context,
    ExpenseProvider provider,
    String category,
    double? current,
  ) {
    final controller = TextEditingController(
      text: current == null
          ? ''
          : (current == current.roundToDouble()
                ? current.toInt().toString()
                : current.toString()),
    );
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text('${provider.t(category)} • ${provider.t('Monthly Limit')}'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            placeholder: provider.t('No limit'),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              // Empty / 0 / invalid removes the limit.
              final limit = parseAmount(controller.text);
              provider.setCategoryBudget(category, limit);
              // Budget alerts need the notification permission.
              if (limit != null && limit > 0) {
                NotificationService.requestPermission();
              }
              Navigator.pop(ctx);
            },
            child: Text(provider.t('Save')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final format = provider.moneyFormat;
    final cycle =
        '${DateFormat('MMM dd').format(provider.budgetStartDate)} - '
        '${DateFormat('MMM dd').format(provider.budgetEndDate)}';
    final over = provider.unallocated < 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          provider.t('Category Budgets'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        actions: const [HelpButton(chapter: 'envelopes')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(cycle, style: const TextStyle(color: Colors.grey)),
          ),
          // How much money is handed out to envelopes
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardOf(isDark),
              border: Border.all(color: AppColors.forDark(isDark).line),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _summaryRow(
                  provider.t('Available to budget'),
                  format.format(provider.spendableIncome),
                ),
                const SizedBox(height: 6),
                _summaryRow(
                  provider.t('Allocated'),
                  format.format(provider.totalAllocated),
                ),
                const Divider(height: 20),
                _summaryRow(
                  provider.t('Unallocated'),
                  format.format(provider.unallocated),
                  color: over ? AppColors.negative : null,
                  bold: true,
                ),
                if (over)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      provider.t('You have allocated more than you can spend.'),
                      style: const TextStyle(
                        color: AppColors.negative,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (final category in provider.expenseCategories)
            _row(context, provider, format, isDark, category),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    Color? color,
    bool bold = false,
  }) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    ExpenseProvider provider,
    MoneyFormat format,
    bool isDark,
    String category,
  ) {
    final limit = provider.categoryLimit(category);
    final spent = provider.categorySpent(category);
    final carry = provider.categoryCarry(category);
    final available = limit == null
        ? 0.0
        : provider.categoryAvailable(category);
    final ratio = (limit == null || available <= 0) ? 0.0 : spent / available;
    // Red only when the limit is passed; otherwise the one blue.
    final color = ratio >= 1 ? AppColors.negative : AppColors.accent;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.cardOf(isDark),
        border: Border.all(color: AppColors.forDark(isDark).line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              onTap: () => _editLimit(context, provider, category, limit),
              title: Text(
                provider.t(category),
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              subtitle: limit == null
                  ? Text(
                      '${provider.t('Spent')}: ${format.format(spent)}  •  ${provider.t('No limit')}',
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            value: ratio.clamp(0.0, 1.0),
                            color: color,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${format.format(spent)} / ${format.format(available)}'
                            '${ratio >= 1 ? '  •  ${provider.t('Over budget')}' : ''}',
                            style: TextStyle(
                              color: ratio >= 1 ? color : null,
                              fontSize: 13,
                            ),
                          ),
                          if (carry > 0)
                            Text(
                              '${provider.t('Carried over')}: ${format.format(carry)}',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
              trailing: const Icon(
                CupertinoIcons.pencil,
                color: Colors.grey,
                size: 20,
              ),
            ),
          ),
          if (limit != null)
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                dense: true,
                title: Text(
                  provider.t('Carry over unused'),
                  style: const TextStyle(fontSize: 14),
                ),
                value: provider.isRollover(category),
                onChanged: (v) => provider.setCategoryRollover(category, v),
              ),
            ),
        ],
      ),
    );
  }
}
