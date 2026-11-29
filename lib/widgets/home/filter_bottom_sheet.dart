import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../logic/money.dart';
import '../../logic/tx_filter.dart';
import '../../providers/expense_provider.dart';

/// Advanced filter: type, categories, wallets, amount range, date range.
Future<void> showTxFilterSheet(BuildContext context, ExpenseProvider provider) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _FilterForm(provider: provider),
    ),
  );
}

class _FilterForm extends StatefulWidget {
  final ExpenseProvider provider;
  const _FilterForm({required this.provider});

  @override
  State<_FilterForm> createState() => _FilterFormState();
}

class _FilterFormState extends State<_FilterForm> {
  late TxType _type;
  late Set<String> _categories;
  late Set<String> _wallets;
  DateTime? _from;
  DateTime? _to;
  final _minController = TextEditingController();
  final _maxController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final f = widget.provider.txFilter;
    _type = f.type;
    _categories = {...f.categories};
    _wallets = {...f.wallets};
    _from = f.from;
    _to = f.to;
    if (f.minAmount != null) _minController.text = _plain(f.minAmount!);
    if (f.maxAmount != null) _maxController.text = _plain(f.maxAmount!);
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1),
      initialDateRange: (_from != null && _to != null)
          ? DateTimeRange(start: _from!, end: _to!)
          : null,
    );
    if (picked != null) {
      setState(() {
        _from = picked.start;
        _to = picked.end;
      });
    }
  }

  void _apply() {
    widget.provider.setTxFilter(
      TxFilter(
        type: _type,
        categories: _categories,
        wallets: _wallets,
        minAmount: parseAmount(_minController.text),
        maxAmount: parseAmount(_maxController.text),
        from: _from,
        to: _to,
      ),
    );
    Navigator.pop(context);
  }

  Widget _chips(
    List<String> names,
    Set<String> selected,
    String Function(String) label,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final n in names)
          FilterChip(
            label: Text(label(n)),
            selected: selected.contains(n),
            onSelected: (v) => setState(() {
              if (v) {
                selected.add(n);
              } else {
                selected.remove(n);
              }
            }),
          ),
      ],
    );
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.grey),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    final categories = {...p.expenseCategories, ...p.incomeCategories}.toList()
      ..sort();
    final dateFormat = DateFormat('MMM dd, yyyy');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  p.t('Filter'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  p.clearTxFilter();
                  Navigator.pop(context);
                },
                child: Text(p.t('Reset')),
              ),
            ],
          ),
          _heading(p.t('Type')),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<TxType>(
              groupValue: _type,
              children: {
                TxType.all: Text(p.t('All')),
                TxType.expense: Text(p.t('Expense')),
                TxType.income: Text(p.t('Income')),
                TxType.transfer: Text(p.t('Transfer')),
              },
              onValueChanged: (v) => setState(() => _type = v ?? TxType.all),
            ),
          ),
          _heading(p.t('Categories')),
          _chips(categories, _categories, p.t),
          _heading(p.t('Wallets')),
          _chips(p.activeWallets, _wallets, (w) => w),
          _heading(p.t('Amount')),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: p.t('Min amount')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _maxController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: p.t('Max amount')),
                ),
              ),
            ],
          ),
          _heading(p.t('Date range')),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickRange,
                  icon: const Icon(CupertinoIcons.calendar, size: 16),
                  label: Text(
                    (_from != null && _to != null)
                        ? '${dateFormat.format(_from!)} - ${dateFormat.format(_to!)}'
                        : p.t('Any date'),
                  ),
                ),
              ),
              if (_from != null || _to != null)
                IconButton(
                  tooltip: p.t('Remove'),
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _from = null;
                    _to = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _apply, child: Text(p.t('Apply'))),
          ),
        ],
      ),
    );
  }
}
