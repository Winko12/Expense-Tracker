import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

import 'models/category_item.dart';
import 'models/debt_item.dart';
import 'models/debt_payment.dart';
import 'models/goal_item.dart';
import 'models/recurring_item.dart';
import 'models/template_item.dart';
import 'models/transaction.dart';
import 'models/wallet_item.dart';
import 'providers/expense_provider.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/notification_service.dart';
import 'services/screen_security_service.dart';
import 'services/security_service.dart';
import 'widgets/app_lock_gate.dart';
import 'widgets/quick_actions_handler.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Hive + adapters
  await Hive.initFlutter();
  Hive.registerAdapter(TransactionAdapter());
  Hive.registerAdapter(CategoryItemAdapter());
  Hive.registerAdapter(DebtItemAdapter());
  Hive.registerAdapter(WalletItemAdapter());
  Hive.registerAdapter(RecurringItemAdapter());
  Hive.registerAdapter(GoalItemAdapter());
  Hive.registerAdapter(TemplateItemAdapter());
  Hive.registerAdapter(DebtPaymentAdapter());

  // 2. Open all boxes encrypted (migrates old plain-text data once)
  try {
    await SecurityService.openAllBoxes();
  } catch (e) {
    runApp(StartupErrorApp(message: e.toString()));
    return;
  }

  // 3. Build the provider and load everything
  final provider = ExpenseProvider()
    ..reminderScheduler = NotificationService.syncDailyReminder
    ..alertNotifier = NotificationService.showAlert
    ..screenSecureApplier = ScreenSecurityService.apply
    ..debtReminderScheduler = NotificationService.scheduleDebtReminder
    ..reportReminderScheduler = NotificationService.syncReportReminder
    ..loadCategories()
    ..loadWallets()
    ..loadTransactions()
    ..loadDebts()
    ..loadRecurring()
    ..loadGoals()
    ..loadTemplates();
  await provider.applyRecurring();
  provider.applyScreenSecure(); // restore the screenshot block
  provider.syncAllDebtReminders(); // due-date reminders (not awaited)
  provider.syncReportReminder(); // create due recurring transactions
  provider.syncReminder(); // re-apply the daily reminder (not awaited)

  runApp(ChangeNotifierProvider.value(value: provider, child: const MyApp()));
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const _transitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    },
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        brightness: Brightness.light,
        colorSchemeSeed: Colors.green,
        useMaterial3: true,
        fontFamily: 'SFPro',
        pageTransitionsTheme: _transitions,
      ),

      // The dark theme used to miss the font, so text changed shape in dark mode.
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.green,
        useMaterial3: true,
        fontFamily: 'SFPro',
        pageTransitionsTheme: _transitions,
      ),

      themeMode: ThemeMode.system,

      builder: (context, child) {
        // Respect the phone's font size, but cap it so layouts do not break.
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 1.4,
            ),
          ),
          child: ScrollConfiguration(
            behavior: const MaterialScrollBehavior().copyWith(
              physics: const BouncingScrollPhysics(),
            ),
            child: child!,
          ),
        );
      },

      home: const AppLockGate(child: _Root()),
    );
  }
}

/// First-run tour for new users, otherwise the app.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final done = context.select<ExpenseProvider, bool>((p) => p.onboardingDone);
    if (!done) return const OnboardingScreen();
    return QuickActionsHandler(
      navigatorKey: navigatorKey,
      child: const MainScreen(),
    );
  }
}

/// Shown instead of crashing if the database cannot be opened.
class StartupErrorApp extends StatelessWidget {
  final String message;
  const StartupErrorApp({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 56, color: Colors.red),
                const SizedBox(height: 16),
                const Text(
                  'Could not open your data',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  '$message\n\nYour data was not deleted. Restart the app. '
                  'If this keeps happening, do not uninstall the app; '
                  'contact the developer first.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
