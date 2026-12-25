import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// What the person sees while the database opens (see `AppBootstrap` in
/// main.dart): the same wallet icon the native splash screen shows, at the
/// same size and place, so there is no jump when Flutter takes over. The icon
/// then glides up a little and the app name appears under it. If the app
/// needs longer, this simply holds; main.dart fades it into the app.
class BootSplashApp extends StatelessWidget {
  const BootSplashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppColors.light.page,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.dark.page,
      ),
      home: const SplashView(),
    );
  }
}

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  /// Dark icon for the light theme, white icon for the dark theme (the same
  /// pair the native splash screen uses).
  static const String darkIcon = 'lib/assets/icons/app_icon_dark.png';
  static const String whiteIcon = 'lib/assets/icons/app_icon_white.png';

  /// The icon files are drawn on a square canvas of this size (logical px),
  /// which is how big the native splash screen shows them.
  static const double iconCanvas = 288;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  bool _loaded = false;

  /// Becomes true when the start takes longer than expected; a thin moving
  /// line then shows that the app is still working.
  bool _slow = false;
  Timer? _slowTimer;

  @override
  void initState() {
    super.initState();
    _slowTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _slow = true);
    });
    final reduce = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    if (reduce) {
      _controller.value = 1; // no movement: go straight to the final look
    } else {
      _controller.forward();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Load both icons before the first frame, so the icon does not blink.
    if (!_loaded) {
      _loaded = true;
      precacheImage(const AssetImage(SplashView.darkIcon), context);
      precacheImage(const AssetImage(SplashView.whiteIcon), context);
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  double _phase(double t, double start, double length, Curve curve) =>
      curve.transform(((t - start) / length).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final icon = isDark ? SplashView.whiteIcon : SplashView.darkIcon;

    return Scaffold(
      backgroundColor: p.page,
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          // 1. the icon settles upwards and gets a little smaller
          final settle = _phase(t, 0.0, 0.7, Curves.easeOutCubic);
          // 2. the name appears underneath
          final nameIn = _phase(t, 0.35, 0.65, Curves.easeOutCubic);
          // A Scaffold body only gives a loose size, so a bare Stack would
          // shrink to the icon and sit in the top-left corner. SizedBox.expand
          // makes it fill the screen so the centre is the real centre.
          return SizedBox.expand(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, -20 * settle),
                  child: Transform.scale(
                    scale: 1 - 0.08 * settle,
                    child: Image.asset(
                      icon,
                      width: SplashView.iconCanvas,
                      height: SplashView.iconCanvas,
                      filterQuality: FilterQuality.high,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, 52 + 6 * (1 - nameIn)),
                  child: Opacity(
                    opacity: nameIn,
                    child: Text(
                      'Expense Tracker',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, 92),
                  child: AnimatedOpacity(
                    opacity: _slow ? 1 : 0,
                    duration: const Duration(milliseconds: 300),
                    child: SizedBox(
                      width: 72,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(1),
                        child: LinearProgressIndicator(
                          minHeight: 2,
                          color: p.link,
                          backgroundColor: p.line,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
