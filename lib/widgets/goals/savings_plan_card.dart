import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../logic/money.dart';
import '../../providers/expense_provider.dart';
import '../home/dashboard_cards.dart';
import '../../theme/app_colors.dart';

/// "Savings plan": links the Budget's savings amount to the goals.
/// Once per budget cycle the person confirms "I saved this month" and chooses
/// how much goes into each goal. Shown on Home, Budget and Goals.
class SavingsPlanCard extends StatelessWidget {
  final ExpenseProvider provider;
  const SavingsPlanCard({super.key, required this.provider});

  Future<void> _undo(BuildContext context) async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(provider.t('Take this money back out of your goals?')),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(provider.t('Cancel')),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(provider.t('Undo')),
          ),
        ],
      ),
    );
    if (ok == true) await provider.undoSavingsConfirmation();
  }

  @override
  Widget build(BuildContext context) {
    if (provider.goals.isEmpty) return const SizedBox.shrink();

    final f = provider.moneyFormat;
    final planned = provider.plannedSavings;
    final confirmed = provider.confirmedSavings;

    Widget body;
    if (confirmed != null) {
      body = Row(
        children: [
          const Icon(
            CupertinoIcons.checkmark_circle_fill,
            color: AppColors.positive,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              provider.tf('Saved {amount} this month', {
                'amount': f.format(provider.confirmedSavingsTotal),
              }),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => _undo(context),
            child: Text(provider.t('Undo')),
          ),
        ],
      );
    } else {
      // Always possible to add savings: with a plan the amounts are prefilled,
      // without one the person types them (a plan can be 0 when the budget
      // has no money left this cycle, even though a savings amount is set).
      final String message;
      if (planned > 0) {
        message = provider.tf('Plan for this month: {amount}', {
          'amount': f.format(planned),
        });
      } else if (provider.savingsValue > 0) {
        message = provider.t(
          'There is no money left to save in this budget cycle. You can still add an amount by hand.',
        );
      } else {
        message = provider.t(
          'No savings planned. Set a savings amount in Budget, or add an amount by hand.',
        );
      }
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => showSavingsConfirmSheet(context, provider),
              child: Text(provider.t('Confirm savings for this month')),
            ),
          ),
        ],
      );
    }

    return DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.flag_fill,
                size: 18,
                color: AppColors.accent,
              ),
              const SizedBox(width: 8),
              Text(
                provider.t('Savings plan'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          body,
        ],
      ),
    );
  }
}

/// The sheet where the person chooses the amount for each goal.
Future<void> showSavingsConfirmSheet(
  BuildContext context,
  ExpenseProvider provider,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _ConfirmSheet(provider: provider),
    ),
  );
}

class _ConfirmSheet extends StatefulWidget {
  final ExpenseProvider provider;
  const _ConfirmSheet({required this.provider});

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    final suggestion = widget.provider.suggestedSavingsSplit();
    for (final g in widget.provider.goals) {
      final v = suggestion[g.id] ?? 0;
      _controllers[g.id] = TextEditingController(
        text: v <= 0 ? '' : (v % 1 == 0 ? v.toStringAsFixed(0) : '$v'),
      );
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, double> _amounts() => {
    for (final e in _controllers.entries) e.key: parseAmount(e.value.text) ?? 0,
  };

  double get _total =>
      _amounts().values.where((v) => v > 0).fold<double>(0, (a, b) => a + b);

  Future<void> _confirm() async {
    final nav = Navigator.of(context);
    await widget.provider.confirmSavings(_amounts());
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final f = provider.moneyFormat;
    final plan = provider.plannedSavings;
    final total = _total;
    final diff = roundMoney(plan - total);

    String? note;
    Color noteColor = Colors.grey;
    if (plan > 0 && total > 0 && diff > 0.005) {
      note = provider.tf('{amount} is not in any goal', {
        'amount': f.format(diff),
      });
    } else if (plan > 0 && diff < -0.005) {
      note = provider.tf('More than your plan by {amount}', {
        'amount': f.format(-diff),
      });
      noteColor = AppColors.accent;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            provider.t('Put the savings for this month into your goals'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            '${provider.tf('Plan for this month: {amount}', {'amount': f.format(plan)})}'
            '\n${provider.t('You can change each amount.')}',
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 16),
          for (final g in provider.goals)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${f.format(g.savedAmount)} / ${f.format(g.targetAmount)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _controllers[g.id],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.right,
                      decoration: InputDecoration(
                        hintText: '0',
                        prefixText: '${provider.currencySymbol} ',
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 24),
          Text(
            provider.tf('Total: {amount}', {'amount': f.format(total)}),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                note,
                style: TextStyle(color: noteColor, fontSize: 13),
              ),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: total > 0 ? _confirm : null,
              child: Text(provider.t('Confirm')),
            ),
          ),
        ],
      ),
    );
  }
}
