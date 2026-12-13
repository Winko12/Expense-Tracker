import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers/expense_provider.dart';
import 'debt_details_sheet.dart';

/// All open debts with one person, with "Settle all" and "Send reminder".
Future<void> showPersonDebtsSheet(
  BuildContext context,
  PersonDebtSummary person,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _PersonDebts(personKey: person.key),
  );
}

class _PersonDebts extends StatelessWidget {
  final String personKey;
  const _PersonDebts({required this.personKey});

  @override
  Widget build(BuildContext context) {
    final p = Provider.of<ExpenseProvider>(context);
    final format = p.moneyFormat;
    PersonDebtSummary? person;
    for (final x in p.debtsByPerson) {
      if (x.key == personKey) person = x;
    }
    if (person == null) {
      // everything with this person was settled meanwhile
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      });
      return const SizedBox(height: 120);
    }
    final summary = person;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            summary.name,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (summary.owedToMe > 0)
            Text(
              '${p.t('Owes you')}: ${format.format(summary.owedToMe)}',
              style: const TextStyle(
                color: CupertinoColors.activeGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          if (summary.iOwe > 0)
            Text(
              '${p.t('You owe')}: ${format.format(summary.iOwe)}',
              style: const TextStyle(
                color: CupertinoColors.destructiveRed,
                fontWeight: FontWeight.w600,
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () async {
                  final ok = await showCupertinoDialog<bool>(
                    context: context,
                    builder: (ctx) => CupertinoAlertDialog(
                      title: Text('${p.t('Settle All')}?'),
                      actions: [
                        CupertinoDialogAction(
                          child: Text(p.t('Cancel')),
                          onPressed: () => Navigator.pop(ctx, false),
                        ),
                        CupertinoDialogAction(
                          isDefaultAction: true,
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(p.t('Settle All')),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) await p.settleAllWith(summary.key);
                },
                icon: const Icon(CupertinoIcons.checkmark_seal, size: 18),
                label: Text(p.t('Settle All')),
              ),
              if (summary.owedToMe > 0)
                OutlinedButton.icon(
                  onPressed: () {
                    final oldest = summary.debts
                        .map((d) => d.date)
                        .reduce((a, b) => a.isBefore(b) ? a : b);
                    SharePlus.instance.share(
                      ShareParams(
                        text: p.personReminderMessage(
                          summary,
                          DateFormat('MMM dd, yyyy').format(oldest),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(CupertinoIcons.paperplane, size: 18),
                  label: Text(p.t('Send Reminder')),
                ),
            ],
          ),
          const SizedBox(height: 16),
          for (final d in summary.debts)
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => showDebtDetails(context, p, d),
                leading: Icon(
                  d.isOwedToMe
                      ? CupertinoIcons.arrow_down_left_circle_fill
                      : CupertinoIcons.arrow_up_right_circle_fill,
                  color: d.isOwedToMe
                      ? CupertinoColors.activeGreen
                      : CupertinoColors.destructiveRed,
                ),
                title: Text(format.format(p.remainingOf(d))),
                subtitle: Text(
                  '${DateFormat('MMM dd, yyyy').format(d.date)}'
                  '${d.note.isNotEmpty ? ' • ${d.note}' : ''}'
                  '${d.dueDate != null ? ' • ${dueLabel(p, d.dueDate!)}' : ''}',
                ),
                trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
              ),
            ),
        ],
      ),
    );
  }
}
