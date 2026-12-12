import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

import '../../logic/money.dart';
import '../../models/transaction.dart';
import '../../providers/expense_provider.dart';
import '../../screens/add_transaction_screen.dart';

class TransactionTile extends StatelessWidget {
  final Transaction tx;
  final ExpenseProvider provider;

  const TransactionTile({super.key, required this.tx, required this.provider});

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Food':
        return Icons.fastfood_rounded;
      case 'Transport':
        return Icons.directions_car_rounded;
      case 'Shopping':
        return Icons.local_mall_rounded;
      case 'Bills':
        return Icons.receipt_rounded;
      case 'Entertainment':
        return Icons.movie_rounded;
      case 'Salary':
        return Icons.work_rounded;
      case 'Transfer':
        return Icons.swap_horiz_rounded;
      default:
        return Icons.category_rounded;
    }
  }

  // NEW: A beautiful iOS-style View Popup!
  void _showViewDetails(BuildContext context) {
    final format = provider.moneyFormat;
    final messenger = ScaffoldMessenger.of(context);
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(
          provider.displayTitle(tx),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        message: Column(
          children: [
            Text(
              '${provider.t(tx.isExpense ? 'Expense' : 'Income')}: ${format.format(tx.amount)}',
              style: TextStyle(
                fontSize: 18,
                color: tx.isExpense
                    ? CupertinoColors.destructiveRed
                    : CupertinoColors.activeGreen,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${provider.t('Date')}: ${DateFormat('MMMM dd, yyyy').format(tx.date)}',
              style: const TextStyle(fontSize: 16),
            ),
            Text(
              '${provider.t('Category')}: ${provider.t(tx.category)}',
              style: const TextStyle(fontSize: 16),
            ),
            Text(
              '${provider.t('Wallet')}: ${tx.paymentMethod}',
              style: const TextStyle(fontSize: 16),
            ),
            if (tx.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(tx.note, style: const TextStyle(fontSize: 15)),
            ],
            if (tx.receiptPath != null &&
                File(tx.receiptPath!).existsSync()) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(tx.receiptPath!),
                  height: 180,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ],
          ],
        ),
        actions: tx.isTransfer
            ? null
            : [
                CupertinoActionSheetAction(
                  onPressed: () async {
                    Navigator.pop(context);
                    await provider.addTransaction(
                      Transaction(
                        id: newId(),
                        title: tx.title,
                        amount: tx.amount,
                        date: DateTime.now(),
                        isExpense: tx.isExpense,
                        category: tx.category,
                        paymentMethod: tx.paymentMethod,
                        note: tx.note,
                      ),
                    );
                    messenger.showSnackBar(
                      SnackBar(content: Text(provider.t('Added for today'))),
                    );
                  },
                  child: Text(provider.t('Repeat today')),
                ),
                CupertinoActionSheetAction(
                  onPressed: () async {
                    Navigator.pop(context);
                    final saved = await provider.saveAsTemplate(tx);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          provider.t(
                            saved ? 'Template saved' : 'Already in templates',
                          ),
                        ),
                      ),
                    );
                  },
                  child: Text(provider.t('Save as Template')),
                ),
              ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: Text(provider.t('Close')),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final format = provider.moneyFormat;
    final color = tx.isTransfer
        ? const Color(0xFF8E8E93)
        : tx.isExpense
        ? const Color(0xFFFF3B30)
        : const Color(0xFF34C759);

    return Dismissible(
      key: Key(tx.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        return await showCupertinoDialog<bool>(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: Text(provider.t('Are you sure?')),
            content: Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(provider.t('This action cannot be undone.')),
            ),
            actions: [
              CupertinoDialogAction(
                child: Text(provider.t('Cancel')),
                onPressed: () => Navigator.pop(ctx, false),
              ),
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(provider.t('Delete')),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) async {
        // The tile is gone after this callback, so grab the messenger now.
        final messenger = ScaffoldMessenger.of(context);
        final removed = await provider.deleteTransaction(tx);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(provider.t('Transaction deleted')),
              action: SnackBarAction(
                label: provider.t('Undo'),
                onPressed: () => provider.restoreTransactions(removed),
              ),
            ),
          );
      },
      child: Semantics(
        button: true,
        label:
            '${provider.displayTitle(tx)}, '
            '${provider.t(tx.isExpense ? 'Expense' : 'Income')}, '
            '${format.format(tx.amount)}, '
            '${DateFormat('MMM dd').format(tx.date)}',
        excludeSemantics: true,
        child: GestureDetector(
          // CLICKING THE ROW OPENS EDIT (transfers can only be viewed)
          onTap: () => tx.isTransfer
              ? _showViewDetails(context)
              : Navigator.push(
                  context,
                  CupertinoPageRoute(
                    fullscreenDialog: true,
                    builder: (context) =>
                        AddTransactionScreen(existingTransaction: tx),
                  ),
                ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF1C1C1E)
                  : Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                // CLICKING THE ICON OPENS VIEW DETAILS
                GestureDetector(
                  onTap: () => _showViewDetails(context),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _getCategoryIcon(tx.category),
                      color: color,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        provider.displayTitle(tx),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${tx.paymentMethod} • ${DateFormat('MMM dd').format(tx.date)}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${tx.isExpense ? '- ' : '+ '}${format.format(tx.amount)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).animate().fade().slideX(begin: 0.05, end: 0);
  }
}
