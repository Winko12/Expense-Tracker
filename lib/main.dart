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
import 'theme/app_colors.dart';
import 'widgets/common/app_toast.dart';
import 'logic/app_fonts.dart';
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
  await provider.repairDebtRows(); // lent / borrowed money is not income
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

  ThemeData _theme(Brightness brightness, String? english, String burmese) {
    return ThemeData(
      brightness: brightness,
      colorScheme: AppColors.scheme(brightness),
      scaffoldBackgroundColor: AppColors.forDark(
        brightness == Brightness.dark,
      ).page,
      useMaterial3: true,
      cardTheme: CardThemeData(
        color: AppColors.forDark(brightness == Brightness.dark).card,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: AppColors.forDark(brightness == Brightness.dark).line,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.forDark(brightness == Brightness.dark).line,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.forDark(brightness == Brightness.dark).card,
        side: BorderSide(
          color: AppColors.forDark(brightness == Brightness.dark).line,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.forDark(brightness == Brightness.dark).card,
        surfaceTintColor: Colors.transparent,
      ),
      // English letters and digits come from the chosen font. Burmese letters
      // are not in those fonts, so Flutter takes them from the Burmese font.
      fontFamily: english,
      fontFamilyFallback: [burmese],
      pageTransitionsTheme: _transitions,
      snackBarTheme: AppToast.theme(brightness),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilds the whole app when the person picks another font in Settings.
    final englishFont = AppFonts.englishById(
      context.select<ExpenseProvider, String>((p) => p.englishFontId),
    );
    final burmeseFont = AppFonts.burmeseById(
      context.select<ExpenseProvider, String>((p) => p.burmeseFontId),
    );
    final userScale = context.select<ExpenseProvider, double>(
      (p) => p.fontScale,
    );

    return MaterialApp(
      title: 'Expense Tracker',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,

      theme: _theme(Brightness.light, englishFont.family, burmeseFont.family!),
      darkTheme: _theme(
        Brightness.dark,
        englishFont.family,
        burmeseFont.family!,
      ),

      themeMode: ThemeMode.system,

      builder: (context, child) {
        // Respect the phone's font size, add the size chosen in Settings,
        // and cap the result so layouts do not break.
        final media = MediaQuery.of(context);
        final scale = (media.textScaler.scale(1.0) * userScale).clamp(0.8, 1.6);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(scale.toDouble())),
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
                const Icon(
                  Icons.error_outline,
                  size: 56,
                  color: AppColors.negative,
                ),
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
