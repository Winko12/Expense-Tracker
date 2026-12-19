import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../logic/debt_math.dart';
import '../models/debt_item.dart';
import '../providers/expense_provider.dart';
import '../widgets/common/add_debt_bottom_sheet.dart';
import '../widgets/debts/debt_details_sheet.dart';
import '../widgets/debts/payment_sheet.dart';
import '../widgets/debts/person_debts_sheet.dart';
import '../widgets/debts/split_bill_sheet.dart';
import '../widgets/help_button.dart';

enum _Mode { active, people, settled }

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  _Mode _mode = _Mode.people; // who owes what comes first
  final ScrollController _scrollController = ScrollController();
  int _limit = 15;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 50) {
        setState(() => _limit += 15);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// One number first: what is owed to me minus what I owe.
  Widget _buildHero(
    ExpenseProvider provider,
    dynamic format,
    double owedToMe,
    double iOwe,
    double netDebt,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final positive = netDebt >= 0;
    final bg = positive ? scheme.primary : const Color(0xFFC62828);
    final fg = positive ? scheme.onPrimary : Colors.white;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            provider.t('Net Debt'),
            style: TextStyle(color: fg.withValues(alpha: 0.9), fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            format.format(netDebt),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: 34,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 16,
            children: [
              Text(
                '${provider.t('Owed to Me')} ${format.format(owedToMe)}',
                style: TextStyle(
                  color: fg.withValues(alpha: 0.9),
                  fontSize: 13,
                ),
              ),
              Text(
                '${provider.t('I Owe')} ${format.format(iOwe)}',
                style: TextStyle(
                  color: fg.withValues(alpha: 0.9),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Tap to jump to the open debts, where the late ones show a red chip.
  Widget _overdueBanner(ExpenseProvider provider, int count) {
    const color = CupertinoColors.systemOrange;
    return GestureDetector(
      onTap: () => setState(() {
        _mode = _Mode.active;
        _limit = 15;
      }),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(
              CupertinoIcons.exclamationmark_triangle_fill,
              color: color,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                provider.tf('{count} overdue', {'count': '$count'}),
                style: const TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            const Icon(CupertinoIcons.chevron_right, color: color, size: 16),
          ],
        ),
      ),
    );
  }

  Future<bool?> _confirm(
    BuildContext context,
    ExpenseProvider provider,
    String title, {
    required String action,
    bool destructive = false,
  }) {
    return showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        actions: [
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          CupertinoDialogAction(
            isDestructiveAction: destructive,
            isDefaultAction: !destructive,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
  }

  Widget _dueChip(ExpenseProvider provider, DateTime due) {
    final color = dueColor(due);
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        dueLabel(provider, due),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _debtCard(
    BuildContext context,
    ExpenseProvider provider,
    DebtItem debt,
    bool isDark,
  ) {
    final format = provider.moneyFormat;
    final color = debt.isOwedToMe
        ? CupertinoColors.activeGreen
        : CupertinoColors.destructiveRed;
    final icon = debt.isOwedToMe
        ? CupertinoIcons.arrow_down_left_circle_fill
        : CupertinoIcons.arrow_up_right_circle_fill;
    final paid = provider.paidOf(debt);
    final left = provider.remainingOf(debt);
    final partly = !debt.isSettled && paid > 0;

    final subtitle = StringBuffer(
      '${debt.paymentMethod} • ${DateFormat('MMM dd, yyyy').format(debt.date)}',
    );
    if (debt.note.isNotEmpty) subtitle.write(' • ${debt.note}');

    return Dismissible(
      key: Key(debt.id),
      direction: DismissDirection.horizontal,
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: CupertinoColors.activeBlue,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        child: Icon(
          debt.isSettled
              ? CupertinoIcons.arrow_uturn_left
              : CupertinoIcons.money_dollar_circle_fill,
          color: Colors.white,
          size: 28,
        ),
      ),
      secondaryBackground: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: CupertinoColors.destructiveRed,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(CupertinoIcons.trash, color: Colors.white, size: 28),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          final ok = await _confirm(
            context,
            provider,
            provider.t('Are you sure?'),
            action: provider.t('Delete'),
            destructive: true,
          );
          if (ok == true) provider.deleteDebt(debt);
          return ok;
        }
        if (debt.isSettled) {
          final ok = await _confirm(
            context,
            provider,
            '${provider.t('Unsettle')}?',
            action: provider.t('Unsettle'),
          );
          if (ok == true) provider.unsettleDebt(debt);
          return ok;
        }
        // swipe right on an open debt: record a payment, keep the card
        if (context.mounted) showPaymentSheet(context, provider, debt);
        return false;
      },
      child: GestureDetector(
        onTap: () => showDebtDetails(context, provider, debt),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 36),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          debt.personName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle.toString(),
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (debt.isSettled && debt.settledDate != null)
                          Text(
                            '${provider.t('Settled')}: ${DateFormat('MMM dd, yyyy').format(debt.settledDate!)}',
                            style: const TextStyle(
                              color: CupertinoColors.activeBlue,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          )
                        else if (debt.dueDate != null)
                          _dueChip(provider, debt.dueDate!),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        format.format(debt.isSettled ? debt.amount : left),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: color,
                        ),
                      ),
                      if (partly)
                        Text(
                          '${provider.t('of')} ${format.format(debt.amount)}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (!debt.isSettled)
                Align(
                  alignment: Alignment.centerRight,
                  child: CupertinoButton(
                    padding: const EdgeInsets.only(top: 8),
                    minimumSize: Size.zero,
                    onPressed: () => showPaymentSheet(context, provider, debt),
                    child: Text(
                      provider.t('Record Payment'),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
              if (partly) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: DebtMath.progress(debt.amount, paid),
                  minHeight: 5,
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ],
          ),
        ),
      ),
    ).animate().fade().slideX(begin: 0.05, end: 0);
  }

  Widget _personCard(
    BuildContext context,
    ExpenseProvider provider,
    PersonDebtSummary person,
    bool isDark,
  ) {
    final format = provider.moneyFormat;
    var total = 0.0;
    var paid = 0.0;
    for (final d in person.debts) {
      total += d.amount;
      paid += provider.paidOf(d);
    }
    final repaid = total <= 0 ? 0.0 : (paid / total).clamp(0.0, 1.0);
    return GestureDetector(
      onTap: () => showPersonDebtsSheet(context, person),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  child: Text(
                    person.name.isEmpty ? '?' : person.name.characters.first,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '${person.debts.length} ${provider.t('open')}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      if (person.nextDue != null)
                        _dueChip(provider, person.nextDue!),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (person.owedToMe > 0) ...[
                      Text(
                        provider.t('Owed to Me'),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        format.format(person.owedToMe),
                        style: const TextStyle(
                          color: CupertinoColors.activeGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ],
                    if (person.iOwe > 0) ...[
                      Text(
                        provider.t('I Owe'),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        format.format(person.iOwe),
                        style: const TextStyle(
                          color: CupertinoColors.destructiveRed,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            // How much of it has been paid back so far.
            if (repaid > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: LinearProgressIndicator(
                  value: repaid,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                  color: Theme.of(context).colorScheme.primary,
                  backgroundColor: Colors.grey.withValues(alpha: 0.2),
                ),
              ),
          ],
        ),
      ).animate().fade(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final format = provider.moneyFormat;
    final settledView = _mode == _Mode.settled;

    final fullList = settledView ? provider.settledDebts : provider.activeDebts;
    final people = provider.debtsByPerson;
    final itemCount = _mode == _Mode.people ? people.length : fullList.length;
    final hasMore = _mode != _Mode.people && fullList.length > _limit;
    final displayList = fullList.take(_limit).toList();

    final owedToMe = settledView
        ? provider.settledOwedToMe
        : provider.activeOwedToMe;
    final iOwe = settledView ? provider.settledIOwe : provider.activeIOwe;
    final netDebt = settledView
        ? provider.settledNetDebt
        : provider.activeNetDebt;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final overdueCount = settledView
        ? 0
        : fullList
              .where((d) => d.dueDate != null && d.dueDate!.isBefore(today))
              .length;

    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 25.0, sigmaY: 25.0),
              child: Container(
                color: isDark
                    ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                    : const Color(0xFFEBF4FF).withValues(alpha: 0.6),
              ),
            ),
          ),
          title: Text(
            provider.t('Debts'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            const HelpButton(chapter: 'debts'),
            IconButton(
              tooltip: provider.t('Split Bill'),
              icon: const Icon(CupertinoIcons.person_2),
              onPressed: () => showSplitBillSheet(context, provider),
            ),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              children: [
                _buildHero(provider, format, owedToMe, iOwe, netDebt),
                if (overdueCount > 0) ...[
                  const SizedBox(height: 12),
                  _overdueBanner(provider, overdueCount),
                ],
              ],
            ).animate().fade().slideY(begin: -0.1, end: 0),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: CupertinoSlidingSegmentedControl<_Mode>(
                groupValue: _mode,
                children: {
                  _Mode.people: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(provider.t('By Person')),
                  ),
                  _Mode.active: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(provider.t('Active')),
                  ),
                  _Mode.settled: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(provider.t('Settled')),
                  ),
                },
                onValueChanged: (val) => setState(() {
                  _mode = val ?? _Mode.active;
                  _limit = 15;
                }),
              ),
            ),
          ),
        ),
        if (_mode == _Mode.active && itemCount > 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 4),
              child: Text(
                provider.t('Swipe right to record a payment, left to delete'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ),
        if (itemCount == 0)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    CupertinoIcons.person_2_fill,
                    size: 48,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    provider.t('No debts here yet.'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_mode == _Mode.active) ...[
                    const SizedBox(height: 6),
                    Text(
                      provider.t(
                        'Lent or borrowed money? Add it here so you never forget.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () =>
                          showAddDebtBottomSheet(context, provider),
                      icon: const Icon(CupertinoIcons.add),
                      label: Text(provider.t('Add Debt')),
                    ),
                  ],
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  if (_mode == _Mode.people) {
                    return _personCard(
                      context,
                      provider,
                      people[index],
                      isDark,
                    );
                  }
                  if (index == displayList.length) {
                    return const Padding(
                      padding: EdgeInsets.all(20.0),
                      child: Center(child: CupertinoActivityIndicator()),
                    );
                  }
                  return _debtCard(
                    context,
                    provider,
                    displayList[index],
                    isDark,
                  );
                },
                childCount: _mode == _Mode.people
                    ? people.length
                    : displayList.length + (hasMore ? 1 : 0),
              ),
            ),
          ),
        if (itemCount > 0 && !settledView)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 4, 28, 0),
              child: Text(
                provider.t(
                  'Lent money is already taken off what you can spend, and comes back when it is repaid.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}
