import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../logic/money.dart';
import '../../providers/expense_provider.dart';
import 'app_toast.dart';
import '../../theme/app_colors.dart';

/// Moves money from one wallet to another. A transfer is stored as two linked
/// transactions and is NOT counted as income or expense.
Future<void> showTransferBottomSheet(
  BuildContext context,
  ExpenseProvider provider,
) {
  if (provider.activeWallets.length < 2) {
    AppToast.show(
      ScaffoldMessenger.of(context),
      provider.t('Choose different wallets'),
      isError: true,
    );
    return Future.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _TransferForm(provider: provider),
    ),
  );
}

class _TransferForm extends StatefulWidget {
  final ExpenseProvider provider;
  const _TransferForm({required this.provider});

  @override
  State<_TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends State<_TransferForm> {
  final _amountController = TextEditingController();
  late String _from;
  late String _to;
  DateTime _date = DateTime.now();
  String? _error;

  @override
  void initState() {
    super.initState();
    final wallets = widget.provider.activeWallets;
    _from = wallets[0];
    _to = wallets[1];
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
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
    if (_from == _to) {
      setState(() => _error = p.t('Choose different wallets'));
      return;
    }
    await p.addTransfer(
      fromWallet: _from,
      toWallet: _to,
      amount: amount,
      date: _date,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    final wallets = p.activeWallets;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.t('Transfer Between Wallets'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _from,
            decoration: InputDecoration(labelText: p.t('From')),
            items: [
              for (final w in wallets)
                DropdownMenuItem(value: w, child: Text(w)),
            ],
            onChanged: (v) => setState(() => _from = v ?? _from),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _to,
            decoration: InputDecoration(labelText: p.t('To')),
            items: [
              for (final w in wallets)
                DropdownMenuItem(value: w, child: Text(w)),
            ],
            onChanged: (v) => setState(() => _to = v ?? _to),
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
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.t('Date')),
              trailing: Text(DateFormat('MMM dd, yyyy').format(_date)),
              onTap: _pickDate,
            ),
          ),
          Text(
            p.t('Transfers are not counted as income or expense.'),
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.negative)),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: Text(p.t('Save'))),
        ],
      ),
    );
  }
}
