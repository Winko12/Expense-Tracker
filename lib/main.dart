import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'logic/app_fonts.dart';
import 'providers/expense_provider.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/app_log.dart';
import 'services/notification_service.dart';
import 'services/screen_security_service.dart';
import 'services/security_service.dart';
import 'theme/app_colors.dart';
import 'widgets/app_lock_gate.dart';
import 'widgets/common/app_toast.dart';
import 'widgets/quick_actions_handler.dart';
import 'widgets/startup_splash.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Start drawing at once. The database opens while the splash animation
  // plays, so the wait is no longer a still screen.
  runApp(const AppBootstrap());
}

/// Opens the database in the background, then swaps the splash for the app.
class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  ExpenseProvider? _provider;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final watch = Stopwatch()..start();
    try {
      // The splash animation needs about this long, so a fast start is not
      // cut short.
      final minimum = Future<void>.delayed(const Duration(milliseconds: 800));

      // Let the splash draw its first frame before the heavy work starts,
      // otherwise the animation can be frozen from the very beginning.
      await WidgetsBinding.instance.endOfFrame;

      // 1. Open the encrypted SQLite database. The first start after the
      //    update copies the old Hive data into it (the Hive files are kept
      //    as a backup).
      await SecurityService.openDatabaseEncrypted();
      final databaseMs = watch.elapsedMilliseconds;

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
      provider.applyScreenSecure(); // restore the screenshot block at once
      await provider.repairDebtRows(); // lent / borrowed money is not income
      if (kDebugMode) {
        debugPrint(
          'startup: database $databaseMs ms, '
          'ready ${watch.elapsedMilliseconds} ms',
        );
      }

      await minimum;
      if (!mounted) return;
      setState(() => _provider = provider);

      // Not needed for the first screen: done once the app is showing.
      unawaited(provider.applyRecurring()); // due recurring transactions
      provider.syncAllDebtReminders(); // due-date reminders (not awaited)
      provider.syncReportReminder();
      provider.syncReminder(); // re-apply the daily reminder (not awaited)
    } catch (e, s) {
      AppLog.error('start-up', e, s);
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (_error != null) {
      content = StartupErrorApp(key: const ValueKey('error'), message: _error!);
    } else if (_provider == null) {
      content = const BootSplashApp(key: ValueKey('splash'));
    } else {
      content = ChangeNotifierProvider.value(
        key: const ValueKey('app'),
        value: _provider!,
        child: const MyApp(),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: content,
    );
  }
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

  /// Digits in prices and totals line up in columns (tabular figures).
  static const TextStyle _tab = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextTheme _tabularText = TextTheme(
    displayLarge: _tab,
    displayMedium: _tab,
    displaySmall: _tab,
    headlineLarge: _tab,
    headlineMedium: _tab,
    headlineSmall: _tab,
    titleLarge: _tab,
    titleMedium: _tab,
    titleSmall: _tab,
    bodyLarge: _tab,
    bodyMedium: _tab,
    bodySmall: _tab,
    labelLarge: _tab,
    labelMedium: _tab,
    labelSmall: _tab,
  );

  ThemeData _theme(Brightness brightness, String? english, String burmese) {
    final palette = AppColors.forDark(brightness == Brightness.dark);
    // Corner radii: 10 for buttons, inputs and chips; 16 for cards and sheets.
    final small = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    return ThemeData(
      brightness: brightness,
      colorScheme: AppColors.scheme(brightness),
      scaffoldBackgroundColor: palette.page,
      useMaterial3: true,
      textTheme: _tabularText,
      cardTheme: CardThemeData(
        color: palette.card,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.line),
        ),
      ),
      dividerTheme: DividerThemeData(color: palette.line, thickness: 1),
      chipTheme: ChipThemeData(
        backgroundColor: palette.card,
        shape: small,
        side: BorderSide(color: palette.line),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: small),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: small, elevation: 0),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: small,
          side: BorderSide(color: palette.line),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: small),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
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
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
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
