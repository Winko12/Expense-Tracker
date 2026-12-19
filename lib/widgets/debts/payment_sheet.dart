import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../logic/money.dart';
import '../../models/debt_item.dart';
import '../../providers/expense_provider.dart';
import '../common/app_toast.dart';
import '../../theme/app_colors.dart';

/// Record a (partial) repayment of a debt.
Future<void> showPaymentSheet(
  BuildContext context,
  ExpenseProvider provider,
  DebtItem debt,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _PaymentForm(provider: provider, debt: debt),
    ),
  );
}

class _PaymentForm extends StatefulWidget {
  final ExpenseProvider provider;
  final DebtItem debt;
  const _PaymentForm({required this.provider, required this.debt});

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _amountController = TextEditingController();
  late String _wallet;
  DateTime _date = DateTime.now();
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.provider;
    final left = p.remainingOf(widget.debt);
    _amountController.text = left == left.roundToDouble()
        ? left.toInt().toString()
        : left.toString();
    _wallet = p.activeWallets.contains(widget.debt.paymentMethod)
        ? widget.debt.paymentMethod
        : p.activeWallets.first;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _setFraction(double f) {
    final left = widget.provider.remainingOf(widget.debt);
    final v = (left * f * 100).round() / 100;
    _amountController.text = v == v.roundToDouble()
        ? v.toInt().toString()
        : v.toString();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final p = widget.provider;
    final amount = parseAmount(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = p.t('Please enter a valid amount'));
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final ok = await p.addPayment(
      widget.debt,
      amount,
      date: _date,
      wallet: _wallet,
    );
    if (!mounted) return;
    Navigator.pop(context);
    AppToast.show(
      messenger,
      p.t(ok ? 'Payment saved' : 'Nothing left to pay'),
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    final format = p.moneyFormat;
    final debt = widget.debt;
    final left = p.remainingOf(debt);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.t('Record Payment'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '${debt.personName} • ${p.t('Remaining')}: ${format.format(left)}',
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountController,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: p.t('Amount'),
              prefixText: '${p.currencySymbol} ',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                label: const Text('25%'),
                onPressed: () => _setFraction(0.25),
              ),
              ActionChip(
                label: const Text('50%'),
                onPressed: () => _setFraction(0.5),
              ),
              ActionChip(
                label: Text(p.t('Pay All')),
                onPressed: () => _setFraction(1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _wallet,
            decoration: InputDecoration(labelText: p.t('Wallet')),
            items: [
              for (final w in p.activeWallets)
                DropdownMenuItem(value: w, child: Text(w)),
            ],
            onChanged: (v) => setState(() => _wallet = v ?? _wallet),
          ),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.t('Date')),
              trailing: Text(DateFormat('MMM dd, yyyy').format(_date)),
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
