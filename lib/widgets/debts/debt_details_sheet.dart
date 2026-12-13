import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../logic/debt_math.dart';
import '../../models/debt_item.dart';
import '../../providers/expense_provider.dart';
import '../common/add_debt_bottom_sheet.dart';
import 'payment_sheet.dart';

/// "Overdue 3 days", "Due today", "Due in 2 days", "Due MMM dd".
String dueLabel(ExpenseProvider p, DateTime due) {
  final now = DateTime.now();
  final days = DebtMath.daysUntil(due, now);
  switch (DebtMath.dueStatus(due, now)) {
    case DueStatus.overdue:
      return p.tf('Overdue {days} days', {'days': '${-days}'});
    case DueStatus.today:
      return p.t('Due today');
    case DueStatus.soon:
      return p.tf('Due in {days} days', {'days': '$days'});
    default:
      return '${p.t('Due')} ${DateFormat('MMM dd').format(due)}';
  }
}

Color dueColor(DateTime due) {
  switch (DebtMath.dueStatus(due, DateTime.now())) {
    case DueStatus.overdue:
      return const Color(0xFFFF3B30);
    case DueStatus.today:
    case DueStatus.soon:
      return const Color(0xFFFF9500);
    default:
      return Colors.grey;
  }
}

/// Everything about one debt: progress, repayments, actions.
Future<void> showDebtDetails(
  BuildContext context,
  ExpenseProvider provider,
  DebtItem debt,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _DebtDetails(debt: debt),
  );
}

class _DebtDetails extends StatelessWidget {
  final DebtItem debt;
  const _DebtDetails({required this.debt});

  Future<void> _sendReminder(BuildContext context, ExpenseProvider p) async {
    final text = p.reminderMessage(
      debt,
      DateFormat('MMM dd, yyyy').format(debt.date),
    );
    await SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Widget build(BuildContext context) {
    final p = Provider.of<ExpenseProvider>(context);
    final format = p.moneyFormat;
    final paid = p.paidOf(debt);
    final left = p.remainingOf(debt);
    final progress = DebtMath.progress(debt.amount, paid);
    final payments = p.debtPayments(debt.id);
    final color = debt.isOwedToMe
        ? CupertinoColors.activeGreen
        : CupertinoColors.destructiveRed;
    final due = debt.dueDate;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                debt.isOwedToMe
                    ? CupertinoIcons.arrow_down_left_circle_fill
                    : CupertinoIcons.arrow_up_right_circle_fill,
                color: color,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.personName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      p.t(
                        debt.isOwedToMe
                            ? 'Lent (They owe me)'
                            : 'Borrowed (I owe them)',
                      ),
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (debt.isSettled)
                Chip(label: Text(p.t('Settled')))
              else if (due != null)
                Chip(
                  label: Text(
                    dueLabel(p, due),
                    style: TextStyle(color: dueColor(due)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            color: color,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text('${p.t('Total')}: ${format.format(debt.amount)}'),
              ),
              Text('${p.t('Paid')}: ${format.format(paid)}'),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${p.t('Remaining')}: ${format.format(left)}',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: left > 0 ? color : Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${debt.paymentMethod} • ${DateFormat('MMM dd, yyyy').format(debt.date)}',
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          if (debt.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(debt.note, style: const TextStyle(fontSize: 14)),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!debt.isSettled)
                FilledButton.icon(
                  onPressed: () => showPaymentSheet(context, p, debt),
                  icon: const Icon(
                    CupertinoIcons.money_dollar_circle,
                    size: 18,
                  ),
                  label: Text(p.t('Record Payment')),
                ),
              if (!debt.isSettled)
                OutlinedButton.icon(
                  onPressed: () async {
                    await p.settleDebt(debt);
                  },
                  icon: const Icon(CupertinoIcons.checkmark_seal, size: 18),
                  label: Text(p.t('Settle Remaining')),
                ),
              if (!debt.isSettled && debt.isOwedToMe)
                OutlinedButton.icon(
                  onPressed: () => _sendReminder(context, p),
                  icon: const Icon(CupertinoIcons.paperplane, size: 18),
                  label: Text(p.t('Send Reminder')),
                ),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  showAddDebtBottomSheet(context, p, existingDebt: debt);
                },
                icon: const Icon(CupertinoIcons.pencil, size: 18),
                label: Text(p.t('Edit')),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            p.t('Payment History'),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          const SizedBox(height: 8),
          if (payments.isEmpty)
            Text(
              p.t(debt.isSettled ? 'Settled in one step.' : 'No payments yet.'),
              style: const TextStyle(color: Colors.grey),
            )
          else
            for (final pay in payments)
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(CupertinoIcons.arrow_right_arrow_left),
                  title: Text(format.format(pay.amount)),
                  subtitle: Text(
                    '${DateFormat('MMM dd, yyyy').format(pay.date)} • ${pay.paymentMethod}',
                  ),
                  trailing: IconButton(
                    tooltip: p.t('Delete'),
                    icon: const Icon(CupertinoIcons.delete, size: 20),
                    onPressed: () async {
                      final ok = await showCupertinoDialog<bool>(
                        context: context,
                        builder: (ctx) => CupertinoAlertDialog(
                          title: Text(p.t('Are you sure?')),
                          actions: [
                            CupertinoDialogAction(
                              child: Text(p.t('Cancel')),
                              onPressed: () => Navigator.pop(ctx, false),
                            ),
                            CupertinoDialogAction(
                              isDestructiveAction: true,
                              onPressed: () => Navigator.pop(ctx, true),
                              child: Text(p.t('Delete')),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) await p.deletePayment(pay);
                    },
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
