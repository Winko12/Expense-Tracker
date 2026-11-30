import 'package:flutter/cupertino.dart';

import '../screens/add_transaction_screen.dart';
import '../screens/category_budgets_screen.dart';
import '../screens/category_settings_screen.dart';
import '../screens/goals_screen.dart';
import '../screens/main_screen.dart';
import '../screens/recurring_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/templates_screen.dart';
import '../screens/wallet_settings_screen.dart';
import 'guide_model.dart';

/// Opens the screen a "Try it" button points to.
class TryNavigator {
  const TryNavigator._();

  static const Map<TryTarget, int> _tabs = {
    TryTarget.tabHome: 0,
    TryTarget.tabStats: 1,
    TryTarget.tabDebts: 2,
    TryTarget.tabBudget: 3,
    TryTarget.tabSettings: 4,
  };

  static void go(BuildContext context, TryTarget target) {
    final tab = _tabs[target];
    if (tab != null) {
      // Close the guide and switch the bottom tab.
      Navigator.of(context).popUntil((route) => route.isFirst);
      MainScreen.tab.value = tab;
      return;
    }
    final Widget page;
    switch (target) {
      case TryTarget.addTransaction:
        page = const AddTransactionScreen();
      case TryTarget.wallets:
        page = const WalletSettingsScreen();
      case TryTarget.categories:
        page = const CategorySettingsScreen();
      case TryTarget.categoryBudgets:
        page = const CategoryBudgetsScreen();
      case TryTarget.recurring:
        page = const RecurringScreen();
      case TryTarget.goals:
        page = const GoalsScreen();
      case TryTarget.templates:
        page = const TemplatesScreen();
      case TryTarget.reports:
        page = const ReportsScreen();
      default:
        return;
    }
    Navigator.of(context).push(
      CupertinoPageRoute(
        fullscreenDialog: target == TryTarget.addTransaction,
        builder: (_) => page,
      ),
    );
  }
}
