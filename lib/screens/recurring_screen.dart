import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../logic/money.dart';
import '../logic/recurring_math.dart';
import '../models/recurring_item.dart';
import '../providers/expense_provider.dart';
import '../widgets/help_button.dart';
import '../theme/app_colors.dart';

/// Rules that create a transaction automatically every week / month.
class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  void _openForm(
    BuildContext context,
    ExpenseProvider provider, {
    RecurringItem? item,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _RecurringForm(provider: provider, item: item),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final format = provider.moneyFormat;
    final items = provider.recurringItems;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          provider.t('Recurring Transactions'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        actions: [
          const HelpButton(chapter: 'recurring'),
          IconButton(
            tooltip: provider.t('Add Recurring'),
            icon: const Icon(CupertinoIcons.add, color: AppColors.accent),
            onPressed: () => _openForm(context, provider),
          ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Text(
                provider.t('No recurring transactions yet.'),
                style: const TextStyle(color: Colors.grey),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final color = item.isExpense
                    ? AppColors.negative
                    : AppColors.positive;
                final next = DateFormat(
                  'MMM dd, yyyy',
                ).format(provider.nextOccurrenceOf(item));
                return Dismissible(
                  key: Key(item.id),
                  direction: DismissDirection.endToStart,
                  confirmDismiss: (_) async {
                    return await showCupertinoDialog<bool>(
                      context: context,
                      builder: (ctx) => CupertinoAlertDialog(
                        title: Text(provider.t('Are you sure?')),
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
                  onDismissed: (_) => provider.deleteRecurring(item),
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
                        onTap: () => _openForm(context, provider, item: item),
                        title: Text(
                          item.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${provider.recurringLabel(item.frequency, item.intervalCount)}'
                          ' • ${item.paymentMethod}\n'
                          '${item.isActive ? '${provider.t('Next')}: $next' : provider.t('Paused')}',
                        ),
                        isThreeLine: true,
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${item.isExpense ? '- ' : '+ '}${format.format(item.amount)}',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(
                              height: 28,
                              child: Switch(
                                value: item.isActive,
                                onChanged: (v) {
                                  item.isActive = v;
                                  provider.updateRecurring(item);
                                },
                              ),
                            ),
                          ],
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

class _RecurringForm extends StatefulWidget {
  final ExpenseProvider provider;
  final RecurringItem? item;
  const _RecurringForm({required this.provider, this.item});

  @override
  State<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<_RecurringForm> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  bool _isExpense = true;
  late String _category;
  late String _wallet;
  int _frequency = RecurringMath.monthly;
  final _intervalController = TextEditingController(text: '1');
  DateTime _start = DateTime.now();
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.provider;
    final item = widget.item;
    if (item != null) {
      _titleController.text = item.title;
      _amountController.text = item.amount == item.amount.roundToDouble()
          ? item.amount.toInt().toString()
          : item.amount.toString();
      _isExpense = item.isExpense;
      _category = item.category;
      _wallet = item.paymentMethod;
      _frequency = item.frequency;
      _intervalController.text = '${item.intervalCount}';
      _start = item.startDate;
    } else {
      _category = p.expenseCategories.first;
      _wallet = p.activeWallets.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _intervalController.dispose();
    super.dispose();
  }

  List<String> get _categories {
    final list = _isExpense
        ? widget.provider.expenseCategories
        : widget.provider.incomeCategories;
    // Keep an old value selectable even if its category was removed.
    return list.contains(_category) ? list : [...list, _category];
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _start = picked);
  }

  /// The "every N" typed by the person, or null when it is not 1..999.
  int? get _interval {
    final v = int.tryParse(_intervalController.text.trim());
    if (v == null || v < 1 || v > RecurringMath.maxInterval) return null;
    return v;
  }

  Future<void> _save() async {
    final p = widget.provider;
    final title = _titleController.text.trim();
    final amount = parseAmount(_amountController.text);
    if (title.isEmpty) {
      setState(() => _error = p.t('Please enter a title'));
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = p.t('Please enter a valid amount'));
      return;
    }
    final interval = _interval;
    if (interval == null) {
      setState(
        () => _error = p.t('Repeat every must be a number from 1 to 999'),
      );
      return;
    }
    final item = widget.item;
    if (item == null) {
      await p.addRecurring(
        RecurringItem(
          id: newId(),
          title: title,
          amount: amount,
          isExpense: _isExpense,
          category: _category,
          paymentMethod: _wallet,
          frequency: _frequency,
          intervalCount: interval,
          startDate: _start,
        ),
      );
    } else {
      final scheduleChanged =
          item.frequency != _frequency ||
          item.intervalCount != interval ||
          DateUtils.dateOnly(item.startDate) != DateUtils.dateOnly(_start);
      item
        ..title = title
        ..amount = amount
        ..isExpense = _isExpense
        ..category = _category
        ..paymentMethod = _wallet
        ..frequency = _frequency
        ..intervalCount = interval
        ..startDate = _start;
      if (scheduleChanged) {
        // A changed schedule only creates transactions from today on.
        item.lastGenerated = DateUtils.dateOnly(
          DateTime.now(),
        ).subtract(const Duration(days: 1));
      }
      await p.updateRecurring(item);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    final categories = _categories;
    final wallets = p.activeWallets.contains(_wallet)
        ? p.activeWallets
        : [...p.activeWallets, _wallet];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.t(widget.item == null ? 'Add Recurring' : 'Edit Recurring'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          CupertinoSlidingSegmentedControl<bool>(
            groupValue: _isExpense,
            children: {
              true: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(p.t('Expense')),
              ),
              false: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(p.t('Income')),
              ),
            },
            onValueChanged: (v) => setState(() {
              _isExpense = v ?? true;
              final list = _isExpense
                  ? p.expenseCategories
                  : p.incomeCategories;
              if (!list.contains(_category)) _category = list.first;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            decoration: InputDecoration(labelText: p.t('Title')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: p.t('Amount'),
              prefixText: '${p.currencySymbol} ',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('cat_$_isExpense'),
            initialValue: _category,
            decoration: InputDecoration(labelText: p.t('Category')),
            items: [
              for (final c in categories)
                DropdownMenuItem(value: c, child: Text(p.t(c))),
            ],
            onChanged: (v) => setState(() => _category = v ?? _category),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _wallet,
            decoration: InputDecoration(labelText: p.t('Wallet')),
            items: [
              for (final w in wallets)
                DropdownMenuItem(value: w, child: Text(w)),
            ],
            onChanged: (v) => setState(() => _wallet = v ?? _wallet),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _intervalController,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: p.t('Repeat every')),
          ),
          const SizedBox(height: 10),
          CupertinoSlidingSegmentedControl<int>(
            groupValue: _frequency,
            children: {
              RecurringMath.daily: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(p.t('Days')),
              ),
              RecurringMath.weekly: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(p.t('Weeks')),
              ),
              RecurringMath.monthly: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(p.t('Months')),
              ),
              RecurringMath.yearly: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(p.t('Years')),
              ),
            },
            onValueChanged: (v) =>
                setState(() => _frequency = v ?? RecurringMath.monthly),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _interval == null
                  ? ''
                  : '${p.recurringLabel(_frequency, _interval!)}  •  '
                        '${p.t('Next')}: ${DateFormat('MMM dd, yyyy').format(RecurringMath.nextOccurrence(start: _start, frequency: _frequency, interval: _interval!, now: DateTime.now()))}',
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.t('Start Date')),
              trailing: Text(DateFormat('MMM dd, yyyy').format(_start)),
              onTap: _pickDate,
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.negative),
              ),
            ),
          FilledButton(onPressed: _save, child: Text(p.t('Save'))),
        ],
      ),
    );
  }
}
