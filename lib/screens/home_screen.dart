import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../services/backup_share.dart';
import '../widgets/common/app_toast.dart';
import '../widgets/common/transaction_tile.dart';
import '../widgets/help_button.dart';
import '../widgets/goals/savings_plan_card.dart';
import '../widgets/home/dashboard_cards.dart';
import '../widgets/stats/insights_card.dart';
import 'add_transaction_screen.dart';
import 'main_screen.dart';
import 'transactions_screen.dart';
import '../theme/app_colors.dart';
import '../services/app_log.dart';

/// Home = a dashboard that answers "how am I doing?" at a glance:
/// what I can spend today, this month, wallets, budgets, goals, debts and
/// the latest transactions. The full history lives on [TransactionsScreen].
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _openHistory(BuildContext context) {
    Navigator.push(
      context,
      CupertinoPageRoute<void>(builder: (_) => const TransactionsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ExpenseProvider>(
      builder: (context, provider, child) {
        final recent = provider.transactions.take(5).toList();
        final dateText = DateFormat('EEEE, d MMMM').format(DateTime.now());

        return CustomScrollView(
          slivers: [
            SliverSafeArea(
              sliver: SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // ---- header ----
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dateText,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                provider.t('Dashboard'),
                                style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: provider.t('Privacy Mode'),
                          icon: Icon(
                            provider.privacyMode
                                ? CupertinoIcons.eye_slash
                                : CupertinoIcons.eye,
                          ),
                          onPressed: () =>
                              provider.setPrivacyMode(!provider.privacyMode),
                        ),
                        IconButton(
                          tooltip: provider.t('Search...'),
                          icon: const Icon(CupertinoIcons.search),
                          onPressed: () => _openHistory(context),
                        ),
                        IconButton(
                          tooltip: provider.t('Settings'),
                          icon: const Icon(CupertinoIcons.gear),
                          onPressed: () => MainScreen.tab.value = 4,
                        ),
                        const HelpButton(chapter: 'welcome'),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // ---- hero ----
                    SafeToSpendCard(
                      provider: provider,
                    ).animate().fade().slideY(begin: 0.04, end: 0),
                    const SizedBox(height: 20),
                    QuickActionsRow(
                      provider: provider,
                      showTemplates: !provider.simpleMode,
                    ),

                    // ---- this month ----
                    SectionHeader(title: provider.t('This Month')),
                    MonthSummaryCard(provider: provider),

                    // A short reminder only while this month's savings are not
                    // confirmed. The full card lives on the Budget tab.
                    _SavingsReminder(provider: provider),
                    _BackupReminder(provider: provider),

                    // Where the money is: only useful with more than one wallet.
                    if (provider.activeWallets.length > 1)
                      WalletsStrip(provider: provider),

                    if (provider.simpleMode)
                      // ---- simple: one suggestion at a time ----
                      TryNextCard(provider: provider)
                    else ...[
                      // ---- budgets / goals / debts ----
                      BudgetWatchCard(provider: provider),
                      GoalsCard(provider: provider),
                      DebtsSnapshotCard(provider: provider),

                      // ---- insights (net worth + plain observations) ----
                      if (provider.transactions.isNotEmpty) ...[
                        SectionHeader(title: provider.t('Insights')),
                        InsightsCard(provider: provider),
                      ],
                    ],

                    // ---- recent ----
                    SectionHeader(
                      title: provider.t('Recent Transactions'),
                      actionLabel: recent.isEmpty
                          ? null
                          : provider.t('See All'),
                      onAction: () => _openHistory(context),
                    ),
                    if (recent.isEmpty)
                      DashCard(
                        onTap: () => Navigator.push(
                          context,
                          CupertinoPageRoute<void>(
                            fullscreenDialog: true,
                            builder: (_) => const AddTransactionScreen(),
                          ),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              CupertinoIcons.plus_circle_fill,
                              size: 36,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              provider.t('Add your first transaction'),
                              style: const TextStyle(fontSize: 15),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final tx in recent)
                        TransactionTile(tx: tx, provider: provider),

                    // ---- switch between simple and full ----
                    Center(
                      child: TextButton(
                        onPressed: () =>
                            provider.setSimpleMode(!provider.simpleMode),
                        child: Text(
                          provider.t(
                            provider.simpleMode
                                ? 'Show everything'
                                : 'Switch to simple view',
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One line on Home: "Plan for this month: X" with a Confirm button.
/// It disappears once the savings are confirmed or when there is no plan.
class _SavingsReminder extends StatelessWidget {
  final ExpenseProvider provider;
  const _SavingsReminder({required this.provider});

  @override
  Widget build(BuildContext context) {
    if (provider.goals.isEmpty || provider.confirmedSavings != null) {
      return const SizedBox.shrink();
    }
    final planned = provider.plannedSavings;
    if (planned <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DashCard(
        child: Row(
          children: [
            const Icon(CupertinoIcons.flag_fill, color: AppColors.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                provider.tf('Plan for this month: {amount}', {
                  'amount': provider.moneyFormat.format(planned),
                }),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => showSavingsConfirmSheet(context, provider),
              child: Text(provider.t('Confirm')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown on Home about once a month: back up now, or "Later" (asks again in
/// a week). Disappears for 30 days after a backup.
class _BackupReminder extends StatelessWidget {
  final ExpenseProvider provider;
  const _BackupReminder({required this.provider});

  Future<void> _backUp(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await shareBackup(context, provider);
    } catch (e, s) {
      AppLog.error('backup export', e, s);
      AppToast.show(messenger, provider.t('Invalid file'), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!provider.backupDue) return const SizedBox.shrink();
    final p = AppColors.of(context);
    final last = provider.lastBackupAt;
    final when = last == null
        ? provider.t('No backup yet')
        : provider.tf('Last backup {days} days ago', {
            'days': '${DateTime.now().difference(last).inDays}',
          });
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DashCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(CupertinoIcons.arrow_down_doc, color: Colors.grey),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        provider.t('Back up your data'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        when,
                        style: TextStyle(fontSize: 12, color: p.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              provider.t(
                'Without a backup, your data cannot be recovered if you delete the app or change phones.',
              ),
              style: TextStyle(fontSize: 12, color: p.faint),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: provider.snoozeBackupReminder,
                  child: Text(provider.t('Later')),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => _backUp(context),
                  child: Text(provider.t('Back up now')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
