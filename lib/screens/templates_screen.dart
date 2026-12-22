import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/money.dart';
import '../models/template_item.dart';
import '../providers/expense_provider.dart';
import '../widgets/help_button.dart';
import '../widgets/common/app_toast.dart';
import '../theme/app_colors.dart';

/// Saved quick entries. Tap "+" on a row to add it right now.
class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});

  void _edit(BuildContext context, ExpenseProvider provider, TemplateItem t) {
    final title = TextEditingController(text: t.title);
    final amount = TextEditingController(
      text: t.amount == 0
          ? ''
          : (t.amount == t.amount.roundToDouble()
                ? t.amount.toInt().toString()
                : t.amount.toString()),
    );
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(provider.t('Edit')),
        content: Column(
          children: [
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: title,
              placeholder: provider.t('Title'),
            ),
            const SizedBox(height: 8),
            CupertinoTextField(
              controller: amount,
              placeholder: provider.t('Amount'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              provider.updateTemplate(
                t,
                title: title.text,
                amount: parseAmount(amount.text) ?? 0,
              );
              Navigator.pop(ctx);
            },
            child: Text(provider.t('Save')),
          ),
        ],
      ),
    );
  }

  Future<void> _useNow(
    BuildContext context,
    ExpenseProvider provider,
    TemplateItem t,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    double? amount;
    if (t.amount <= 0) {
      amount = await _askAmount(context, provider, t);
      if (amount == null) return;
    }
    final ok = await provider.useTemplate(t, amount: amount);
    AppToast.show(
      messenger,
      provider.t(ok ? 'Added for today' : 'Please enter a valid amount'),
      isError: !ok,
    );
  }

  Future<double?> _askAmount(
    BuildContext context,
    ExpenseProvider provider,
    TemplateItem t,
  ) {
    final controller = TextEditingController();
    return showCupertinoDialog<double>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(t.title),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            placeholder: provider.t('Amount'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, parseAmount(controller.text)),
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
    final items = provider.templates;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          provider.t('Templates'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        actions: const [HelpButton(chapter: 'add')],
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  provider.t(
                    'No templates yet. Open a transaction and choose Save as Template.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final t = items[i];
                return Dismissible(
                  key: Key(t.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppColors.negative,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(
                      CupertinoIcons.trash,
                      color: Colors.white,
                    ),
                  ),
                  onDismissed: (_) => provider.deleteTemplate(t),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppColors.cardOf(isDark),
                      border: Border.all(color: AppColors.forDark(isDark).line),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        onTap: () => _edit(context, provider, t),
                        title: Text(
                          t.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${provider.t(t.category)} • ${t.paymentMethod}'
                          '${t.amount > 0 ? '  •  ${format.format(t.amount)}' : ''}',
                        ),
                        trailing: IconButton(
                          tooltip: provider.t('Add Now'),
                          icon: Icon(
                            CupertinoIcons.add_circled_solid,
                            color: t.isExpense
                                ? AppColors.negative
                                : AppColors.positive,
                          ),
                          onPressed: () => _useNow(context, provider, t),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
