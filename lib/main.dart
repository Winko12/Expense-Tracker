import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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

  // 1. Open the encrypted SQLite database. The first start after the update
  //    copies the old Hive data into it (the Hive files are kept as a backup).
  try {
    await SecurityService.openDatabaseEncrypted();
  } catch (e) {
    runApp(StartupErrorApp(message: e.toString()));
    return;
  }

  // 2. Build the provider and load everything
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

/// The font used for Burmese text. English letters and digits use 'SFPro';
/// Burmese letters are not in SFPro, so Flutter takes them from this family.
/// To change the font: replace the files listed under `BurmeseFont` in
/// pubspec.yaml (or change this name and the family name there).
const String kBurmeseFont = 'BurmeseFont';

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
        fontFamilyFallback: const [kBurmeseFont],
        pageTransitionsTheme: _transitions,
      ),

      // The dark theme used to miss the font, so text changed shape in dark mode.
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.green,
        useMaterial3: true,
        fontFamily: 'SFPro',
        fontFamilyFallback: const [kBurmeseFont],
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
