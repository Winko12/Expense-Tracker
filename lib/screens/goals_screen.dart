import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../logic/goal_math.dart';
import '../logic/money.dart';
import '../models/goal_item.dart';
import '../providers/expense_provider.dart';
import '../widgets/goals/savings_plan_card.dart';
import '../widgets/help_button.dart';
import '../theme/app_colors.dart';

/// Savings goals with progress, "add money" / "withdraw" and a monthly target.
class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  void _openForm(
    BuildContext context,
    ExpenseProvider provider, {
    GoalItem? goal,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _GoalForm(provider: provider, goal: goal),
      ),
    );
  }

  void _changeAmount(
    BuildContext context,
    ExpenseProvider provider,
    GoalItem goal, {
    required bool add,
  }) {
    final controller = TextEditingController();
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(provider.t(add ? 'Add Money' : 'Withdraw')),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            placeholder: provider.t('Amount'),
          ),
        ),
        actions: [
          const HelpButton(chapter: 'goals'),
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              final value = parseAmount(controller.text);
              if (value != null && value > 0) {
                provider.changeGoalSaved(goal, add ? value : -value);
              }
              Navigator.pop(ctx);
            },
            child: Text(provider.t('Save')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final format = provider.moneyFormat;
    final goals = provider.goals;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          provider.t('Savings Goals'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        actions: [
          IconButton(
            tooltip: provider.t('Add Goal'),
            icon: const Icon(CupertinoIcons.add, color: AppColors.accent),
            onPressed: () => _openForm(context, provider),
          ),
        ],
      ),
      body: goals.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      CupertinoIcons.flag,
                      size: 48,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      provider.t('No goals yet.'),
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: SavingsPlanCard(provider: provider),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: goals.length,
                    itemBuilder: (context, index) {
                      final goal = goals[index];
                      final progress = GoalMath.progress(
                        goal.savedAmount,
                        goal.targetAmount,
                      );
                      final done = progress >= 1;
                      final monthly = GoalMath.monthlyNeeded(
                        saved: goal.savedAmount,
                        target: goal.targetAmount,
                        deadline: goal.deadline,
                        now: DateTime.now(),
                      );
                      return Dismissible(
                        key: Key(goal.id),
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
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(
                            CupertinoIcons.trash,
                            color: Colors.white,
                          ),
                        ),
                        onDismissed: (_) => provider.deleteGoal(goal),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.cardOf(isDark),
                            border: Border.all(
                              color: AppColors.forDark(isDark).line,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      goal.name,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (done)
                                    const Icon(
                                      CupertinoIcons.checkmark_seal_fill,
                                      color: AppColors.positive,
                                    ),
                                  IconButton(
                                    tooltip: provider.t('Edit Goal'),
                                    icon: const Icon(
                                      CupertinoIcons.pencil,
                                      size: 20,
                                      color: Colors.grey,
                                    ),
                                    onPressed: () => _openForm(
                                      context,
                                      provider,
                                      goal: goal,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: progress,
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(4),
                                color: done
                                    ? AppColors.positive
                                    : AppColors.accent,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${format.format(goal.savedAmount)} / ${format.format(goal.targetAmount)}'
                                '  (${(progress * 100).toStringAsFixed(0)}%)',
                                style: const TextStyle(fontSize: 14),
                              ),
                              if (!done)
                                Text(
                                  '${provider.t('Remaining')}: ${format.format(GoalMath.remaining(goal.savedAmount, goal.targetAmount))}',
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                              if (goal.deadline != null)
                                Text(
                                  '${provider.t('Deadline')}: ${DateFormat('MMM dd, yyyy').format(goal.deadline!)}'
                                  '${monthly != null ? '  •  ${format.format(monthly)} / ${provider.t('month')}' : ''}',
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _changeAmount(
                                        context,
                                        provider,
                                        goal,
                                        add: true,
                                      ),
                                      icon: const Icon(
                                        CupertinoIcons.add,
                                        size: 16,
                                      ),
                                      label: Text(provider.t('Add Money')),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: goal.savedAmount <= 0
                                          ? null
                                          : () => _changeAmount(
                                              context,
                                              provider,
                                              goal,
                                              add: false,
                                            ),
                                      icon: const Icon(
                                        CupertinoIcons.minus,
                                        size: 16,
                                      ),
                                      label: Text(provider.t('Withdraw')),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _GoalForm extends StatefulWidget {
  final ExpenseProvider provider;
  final GoalItem? goal;
  const _GoalForm({required this.provider, this.goal});

  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  final _nameController = TextEditingController();
  final _targetController = TextEditingController();
  DateTime? _deadline;
  String? _error;

  @override
  void initState() {
    super.initState();
    final g = widget.goal;
    if (g != null) {
      _nameController.text = g.name;
      _targetController.text = g.targetAmount == g.targetAmount.roundToDouble()
          ? g.targetAmount.toInt().toString()
          : g.targetAmount.toString();
      _deadline = g.deadline;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now.add(const Duration(days: 90)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null) setState(() => _deadline = picked);
  }

  Future<void> _save() async {
    final p = widget.provider;
    final name = _nameController.text.trim();
    final target = parseAmount(_targetController.text);
    if (name.isEmpty) {
      setState(() => _error = p.t('Please enter a title'));
      return;
    }
    if (target == null || target <= 0) {
      setState(() => _error = p.t('Please enter a valid amount'));
      return;
    }
    final goal = widget.goal;
    if (goal == null) {
      await p.addGoal(
        GoalItem(
          id: newId(),
          name: name,
          targetAmount: target,
          deadline: _deadline,
        ),
      );
    } else {
      await p.updateGoal(goal, name: name, target: target, deadline: _deadline);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.t(widget.goal == null ? 'Add Goal' : 'Edit Goal'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(labelText: p.t('Goal name')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _targetController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: p.t('Target'),
              prefixText: '${p.currencySymbol} ',
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.t('Deadline')),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _deadline == null
                        ? p.t('No deadline')
                        : DateFormat('MMM dd, yyyy').format(_deadline!),
                  ),
                  if (_deadline != null)
                    IconButton(
                      tooltip: p.t('Remove'),
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _deadline = null),
                    ),
                ],
              ),
              onTap: _pickDeadline,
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
