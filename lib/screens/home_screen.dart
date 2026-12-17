import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../widgets/common/transaction_tile.dart';
import '../widgets/help_button.dart';
import '../widgets/goals/savings_plan_card.dart';
import '../widgets/home/dashboard_cards.dart';
import '../widgets/stats/insights_card.dart';
import 'add_transaction_screen.dart';
import 'main_screen.dart';
import 'transactions_screen.dart';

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
                                  fontWeight: FontWeight.bold,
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
                    SafeToSpendCard(provider: provider)
                        .animate()
                        .fade()
                        .slideY(begin: 0.04, end: 0),
                    const SizedBox(height: 20),
                    QuickActionsRow(
                      provider: provider,
                      showTemplates: !provider.simpleMode,
                    ),

                    // ---- this month ----
                    SectionHeader(title: provider.t('This Month')),
                    MonthSummaryCard(provider: provider),
                    if (provider.goals.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SavingsPlanCard(provider: provider),
                    ],

                    if (provider.simpleMode)
                      // ---- simple: one suggestion at a time ----
                      TryNextCard(provider: provider)
                    else ...[
                      // ---- wallets / budgets / goals / debts ----
                      WalletsStrip(provider: provider),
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
