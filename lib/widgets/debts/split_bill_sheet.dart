import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../logic/money.dart';
import '../../logic/split_math.dart';
import '../../providers/expense_provider.dart';
import '../../services/notification_service.dart';
import '../common/app_toast.dart';
import '../../theme/app_colors.dart';

/// I paid a bill for several people: my share becomes an expense, every
/// friend's share becomes a debt they owe me.
Future<void> showSplitBillSheet(
  BuildContext context,
  ExpenseProvider provider,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _SplitForm(provider: provider),
    ),
  );
}

class _Friend {
  final TextEditingController name = TextEditingController();
  final TextEditingController amount = TextEditingController();
  bool attached = false; // the Autocomplete listener is added once
  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

class _SplitForm extends StatefulWidget {
  final ExpenseProvider provider;
  const _SplitForm({required this.provider});

  @override
  State<_SplitForm> createState() => _SplitFormState();
}

class _SplitFormState extends State<_SplitForm> {
  final _title = TextEditingController();
  final _total = TextEditingController();
  final List<_Friend> _friends = [_Friend()];
  late String _wallet;
  late String _category;
  DateTime _date = DateTime.now();
  DateTime? _due;
  bool _equal = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.provider;
    _wallet = p.activeWallets.first;
    _category = p.expenseCategories.contains('Food')
        ? 'Food'
        : p.expenseCategories.first;
    for (final c in [_total]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _total.dispose();
    for (final f in _friends) {
      f.dispose();
    }
    super.dispose();
  }

  double get _totalValue => parseAmount(_total.text) ?? 0;

  /// Friends' shares in the order of [_friends] (me is person 0 when equal).
  List<double> get _friendShares {
    if (_equal) {
      final all = SplitMath.equalShares(_totalValue, _friends.length + 1);
      return all.isEmpty ? [] : all.sublist(1);
    }
    return [for (final f in _friends) parseAmount(f.amount.text) ?? 0];
  }

  double get _myShare => SplitMath.myShare(_totalValue, _friendShares);

  Future<void> _pickDate({required bool due}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: due ? (_due ?? now.add(const Duration(days: 7))) : _date,
      firstDate: due ? DateTime(now.year - 1) : DateTime(2000),
      lastDate: due ? DateTime(now.year + 5) : now,
    );
    if (picked == null) return;
    setState(() => due ? _due = picked : _date = picked);
  }

  Future<void> _save() async {
    final p = widget.provider;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = p.t('Please enter a title'));
      return;
    }
    if (_totalValue <= 0) {
      setState(() => _error = p.t('Please enter a valid amount'));
      return;
    }
    final shares = _friendShares;
    final friends = <SplitShare>[
      for (var i = 0; i < _friends.length; i++)
        if (_friends[i].name.text.trim().isNotEmpty && shares[i] > 0)
          SplitShare(_friends[i].name.text.trim(), shares[i]),
    ];
    if (friends.isEmpty) {
      setState(() => _error = p.t('Add at least one friend with a name.'));
      return;
    }
    if (_myShare < 0) {
      setState(() => _error = p.t('The shares are more than the total.'));
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final ok = await p.splitBill(
      title: _title.text,
      total: _totalValue,
      wallet: _wallet,
      category: _category,
      date: _date,
      friends: friends,
      dueDate: _due,
    );
    if (_due != null) NotificationService.requestPermission();
    if (!mounted) return;
    Navigator.pop(context);
    AppToast.show(
      messenger,
      p.t(ok ? 'Bill split saved' : 'Could not split the bill'),
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    final format = p.moneyFormat;
    final shares = _friendShares;
    final dateFormat = DateFormat('MMM dd, yyyy');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.t('Split Bill'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            p.t('I paid the whole bill. Friends owe me their share.'),
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            decoration: InputDecoration(labelText: p.t('Bill title')),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _total,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: p.t('Total'),
              prefixText: '${p.currencySymbol} ',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _wallet,
                  decoration: InputDecoration(labelText: p.t('Wallet')),
                  items: [
                    for (final w in p.activeWallets)
                      DropdownMenuItem(value: w, child: Text(w)),
                  ],
                  onChanged: (v) => setState(() => _wallet = v ?? _wallet),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: InputDecoration(labelText: p.t('Category')),
                  items: [
                    for (final c in p.expenseCategories)
                      DropdownMenuItem(value: c, child: Text(p.t(c))),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? _category),
                ),
              ),
            ],
          ),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.t('Date')),
              trailing: Text(dateFormat.format(_date)),
              onTap: () => _pickDate(due: false),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.t('Due Date')),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _due == null
                        ? p.t('No due date')
                        : dateFormat.format(_due!),
                  ),
                  if (_due != null)
                    IconButton(
                      tooltip: p.t('Remove'),
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _due = null),
                    ),
                ],
              ),
              onTap: () => _pickDate(due: true),
            ),
          ),
          const Divider(),
          Row(
            children: [
              Expanded(
                child: Text(
                  p.t('Friends'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              CupertinoSlidingSegmentedControl<bool>(
                groupValue: _equal,
                children: {
                  true: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      p.t('Equal'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  false: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      p.t('Custom'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                },
                onValueChanged: (v) => setState(() => _equal = v ?? true),
              ),
            ],
          ),
          for (var i = 0; i < _friends.length; i++)
            Padding(
              key: ObjectKey(_friends[i]),
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Autocomplete<String>(
                      optionsBuilder: (value) {
                        final q = value.text.trim().toLowerCase();
                        if (q.isEmpty) return const Iterable<String>.empty();
                        return p.knownPeople.where(
                          (n) => n.toLowerCase().contains(q),
                        );
                      },
                      onSelected: (v) => _friends[i].name.text = v,
                      fieldViewBuilder: (ctx, controller, focus, onSubmit) {
                        // keep our own controller in sync with the field
                        final friend = _friends[i];
                        if (!friend.attached) {
                          friend.attached = true;
                          controller.addListener(
                            () => friend.name.text = controller.text,
                          );
                        }
                        return TextField(
                          controller: controller,
                          focusNode: focus,
                          decoration: InputDecoration(
                            labelText: p.t('Person Name'),
                            isDense: true,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: _equal
                        ? Text(
                            shares.length > i ? format.format(shares[i]) : '-',
                            textAlign: TextAlign.end,
                          )
                        : TextField(
                            controller: _friends[i].amount,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: p.t('Amount'),
                              isDense: true,
                            ),
                          ),
                  ),
                  IconButton(
                    tooltip: p.t('Remove'),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: _friends.length == 1
                        ? null
                        : () => setState(() => _friends.removeAt(i).dispose()),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _friends.add(_Friend())),
              icon: const Icon(CupertinoIcons.person_add, size: 16),
              label: Text(p.t('Add Friend')),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(child: Text(p.t('Your share'))),
                Text(
                  format.format(_myShare),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _myShare < 0 ? AppColors.negative : null,
                  ),
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.negative),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: Text(p.t('Save'))),
        ],
      ),
    );
  }
}
