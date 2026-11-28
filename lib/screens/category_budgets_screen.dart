import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../logic/money.dart';
import '../providers/expense_provider.dart';
import '../services/notification_service.dart';

/// Optional spending limit per expense category, measured over the current
/// budget cycle.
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
    final format = NumberFormat.currency(
      symbol: '${provider.currencySymbol} ',
      decimalDigits: 0,
    );
    final budgets = provider.categoryBudgets;
    final cycle =
        '${DateFormat('MMM dd').format(provider.budgetStartDate)} - '
        '${DateFormat('MMM dd').format(provider.budgetEndDate)}';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          provider.t('Category Budgets'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(cycle, style: const TextStyle(color: Colors.grey)),
          ),
          for (final category in provider.expenseCategories)
            _row(
              context,
              provider,
              format,
              isDark,
              category,
              budgets[category],
            ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    ExpenseProvider provider,
    NumberFormat format,
    bool isDark,
    String category,
    double? limit,
  ) {
    final spent = provider.categorySpent(category);
    final ratio = (limit == null || limit <= 0) ? 0.0 : spent / limit;
    final color = ratio >= 1
        ? const Color(0xFFFF3B30)
        : ratio >= 0.8
        ? const Color(0xFFFF9500)
        : const Color(0xFF34C759);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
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
                      '${format.format(spent)} / ${format.format(limit)}'
                      '${ratio >= 1 ? '  •  ${provider.t('Over budget')}' : ''}',
                      style: TextStyle(
                        color: ratio >= 1 ? color : null,
                        fontSize: 13,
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
    );
  }
}
