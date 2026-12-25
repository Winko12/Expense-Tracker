import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:quick_actions/quick_actions.dart';

import '../providers/expense_provider.dart';
import '../screens/add_transaction_screen.dart';
import 'app_lock_gate.dart';
import '../services/app_log.dart';

/// Long-press the app icon -> "Add expense" / "Add income".
/// While the app is locked the action waits until the user unlocks.
class QuickActionsHandler extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  const QuickActionsHandler({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  @override
  State<QuickActionsHandler> createState() => _QuickActionsHandlerState();
}

class _QuickActionsHandlerState extends State<QuickActionsHandler> {
  static const _expense = 'add_expense';
  static const _income = 'add_income';
  final QuickActions _quickActions = const QuickActions();
  String? _pending;

  @override
  void initState() {
    super.initState();
    AppLockGate.locked.addListener(_onLockChanged);
    _quickActions.initialize(_handle);
    _publishShortcuts();
  }

  @override
  void dispose() {
    AppLockGate.locked.removeListener(_onLockChanged);
    super.dispose();
  }

  Future<void> _publishShortcuts() async {
    // Titles follow the language that was active when the app started.
    final p = context.read<ExpenseProvider>();
    try {
      await _quickActions.setShortcutItems([
        ShortcutItem(type: _expense, localizedTitle: p.t('Add Expense')),
        ShortcutItem(type: _income, localizedTitle: p.t('Add Income')),
      ]);
    } catch (e, s) {
      AppLog.error('home-screen shortcuts', e, s);
    }
  }

  void _handle(String type) {
    if (AppLockGate.locked.value) {
      _pending = type;
      return;
    }
    _open(type);
  }

  void _onLockChanged() {
    final type = _pending;
    if (!AppLockGate.locked.value && type != null) {
      _pending = null;
      _open(type);
    }
  }

  void _open(String type) {
    widget.navigatorKey.currentState?.push(
      CupertinoPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            AddTransactionScreen(initialIsExpense: type == _expense),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
