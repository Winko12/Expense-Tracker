import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../logic/money.dart';
import '../../models/debt_item.dart';
import '../../providers/expense_provider.dart';
import '../../services/notification_service.dart';
import 'ios_form_elements.dart';

void showAddDebtBottomSheet(
  BuildContext context,
  ExpenseProvider provider, {
  DebtItem? existingDebt,
}) {
  final nameController = TextEditingController(
    text: existingDebt?.personName ?? '',
  );
  final amountController = TextEditingController(
    text: existingDebt == null
        ? ''
        : (existingDebt.amount == existingDebt.amount.roundToDouble()
              ? existingDebt.amount.toInt().toString()
              : existingDebt.amount.toString()),
  );
  final noteController = TextEditingController(text: existingDebt?.note ?? '');
  DateTime? dueDate = existingDebt?.dueDate;
  bool isOwedToMe = existingDebt?.isOwedToMe ?? true;

  DateTime selectedDate = existingDebt?.date ?? DateTime.now();
  // NEW: State for Settled Date!
  DateTime? selectedSettledDate = existingDebt?.settledDate;

  String selectedPaymentMethod = existingDebt?.paymentMethod ?? 'Cash';
  final List<String> paymentMethods = provider.activeWallets;
  if (!paymentMethods.contains(selectedPaymentMethod)) {
    selectedPaymentMethod = paymentMethods.first;
  }

  showCupertinoModalPopup(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setModalState) {
        // Dynamic label based on toggle
        String dateLabel = isOwedToMe
            ? provider.t('Lent Date')
            : provider.t('Borrowed Date');

        return Container(
          padding: EdgeInsets.only(
            top: 20,
            left: 16,
            right: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1C1C1E)
                : const Color(0xFFF2F2F7),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Material(
            color: Colors.transparent,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    provider.t(existingDebt != null ? 'Edit Debt' : 'Add Debt'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),

                  CupertinoSlidingSegmentedControl<bool>(
                    groupValue: isOwedToMe,
                    children: {
                      true: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          provider.t('Lent (They owe me)'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      false: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          provider.t('Borrowed (I owe them)'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    },
                    onValueChanged: (val) =>
                        setModalState(() => isOwedToMe = val!),
                  ),
                  const SizedBox(height: 20),

                  IOSTextField(
                    controller: nameController,
                    placeholder: provider.t('Person Name'),
                    icon: CupertinoIcons.person_fill,
                  ),
                  // people used before: one tap fills the name
                  if (existingDebt == null && provider.knownPeople.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final n in provider.knownPeople.take(6))
                            ActionChip(
                              label: Text(n),
                              onPressed: () =>
                                  setModalState(() => nameController.text = n),
                            ),
                        ],
                      ),
                    ),
                  IOSTextField(
                    controller: amountController,
                    placeholder: provider.t('Amount'),
                    icon: CupertinoIcons.money_dollar,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),

                  IOSDropdown(
                    value: selectedPaymentMethod,
                    items: paymentMethods,
                    icon: CupertinoIcons.creditcard,
                    onChanged: (v) =>
                        setModalState(() => selectedPaymentMethod = v!),
                  ),

                  // 1. ORIGINAL DATE PICKER
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: selectedDate.isBefore(DateTime(2000))
                            ? selectedDate
                            : DateTime(2000),
                        lastDate: DateTime.now().isBefore(selectedDate)
                            ? selectedDate
                            : DateTime.now(),
                      );
                      if (picked != null) {
                        setModalState(() => selectedDate = picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF1C1C1E)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.calendar,
                            color: Colors.grey,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '$dateLabel: ${DateFormat('MMM dd, yyyy').format(selectedDate)}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // DUE DATE (optional): drives the reminder
                  GestureDetector(
                    onTap: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate:
                            dueDate ?? now.add(const Duration(days: 7)),
                        firstDate: DateTime(now.year - 1),
                        lastDate: DateTime(now.year + 5),
                      );
                      if (picked != null) {
                        setModalState(() => dueDate = picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF1C1C1E)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.bell,
                            color: Colors.grey,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              dueDate == null
                                  ? '${provider.t('Due Date')}: ${provider.t('No due date')}'
                                  : '${provider.t('Due Date')}: ${DateFormat('MMM dd, yyyy').format(dueDate!)}',
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                          if (dueDate != null)
                            GestureDetector(
                              onTap: () => setModalState(() => dueDate = null),
                              child: const Icon(
                                CupertinoIcons.clear_circled,
                                color: Colors.grey,
                                size: 20,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IOSTextField(
                    controller: noteController,
                    placeholder: provider.t('Notes'),
                    icon: CupertinoIcons.text_alignleft,
                  ),

                  // 2. SETTLED DATE PICKER (Only shows if debt is Settled!)
                  if (existingDebt != null &&
                      existingDebt.isSettled &&
                      selectedSettledDate != null)
                    GestureDetector(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedSettledDate!,
                          firstDate: DateTime(2000),
                          lastDate:
                              DateTime.now().isBefore(selectedSettledDate!)
                              ? selectedSettledDate!
                              : DateTime.now(),
                        );
                        if (picked != null) {
                          setModalState(() => selectedSettledDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF1C1C1E)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              CupertinoIcons.calendar_badge_plus,
                              color: Colors.grey,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '${provider.t('Settled Date')}: ${DateFormat('MMM dd, yyyy').format(selectedSettledDate!)}',
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 8),

                  CupertinoButton.filled(
                    onPressed: () {
                      final name = nameController.text.trim();
                      final amount = parseAmount(amountController.text);
                      if (name.isNotEmpty && amount != null && amount > 0) {
                        if (existingDebt != null) {
                          // UPDATE: Passes both dates!
                          provider.updateDebt(
                            existingDebt,
                            name,
                            amount,
                            isOwedToMe,
                            selectedDate,
                            selectedPaymentMethod,
                            selectedSettledDate,
                            dueDate: dueDate,
                            clearDueDate: dueDate == null,
                            note: noteController.text,
                          );
                        } else {
                          // CREATE!
                          provider.addDebt(
                            DebtItem(
                              id: newId(),
                              personName: name,
                              amount: amount,
                              date: selectedDate,
                              isOwedToMe: isOwedToMe,
                              paymentMethod: selectedPaymentMethod,
                              dueDate: dueDate,
                              note: noteController.text.trim(),
                            ),
                          );
                        }
                        // reminders need the notification permission
                        if (dueDate != null) {
                          NotificationService.requestPermission();
                        }
                        Navigator.pop(ctx);
                      }
                    },
                    child: Text(
                      provider.t('Save'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),

                  if (existingDebt != null) ...[
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: () async {
                        final confirm = await showCupertinoDialog<bool>(
                          context: context,
                          builder: (ctx2) => CupertinoAlertDialog(
                            title: Text(provider.t('Are you sure?')),
                            actions: [
                              CupertinoDialogAction(
                                child: Text(provider.t('Cancel')),
                                onPressed: () => Navigator.pop(ctx2, false),
                              ),
                              CupertinoDialogAction(
                                isDestructiveAction: true,
                                onPressed: () => Navigator.pop(ctx2, true),
                                child: Text(provider.t('Delete')),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          provider.deleteDebt(existingDebt);
                          if (ctx.mounted) Navigator.pop(ctx);
                        }
                      },
                      icon: const Icon(CupertinoIcons.trash),
                      label: Text(provider.t('Delete Debt')),
                      style: TextButton.styleFrom(
                        foregroundColor: CupertinoColors.destructiveRed,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
