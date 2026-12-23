import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The app's own opening animation, shown on top of [child] for about a
/// second. It continues straight from the native splash screen: the same
/// wallet icon at the same size in the same place. The icon then glides up a
/// little, the app name appears under it, and everything fades into the app.
///
/// The app is already being built underneath, so nothing is delayed.
/// Skipped when the phone's "reduce motion" setting is on.
class StartupSplash extends StatefulWidget {
  final Widget child;
  const StartupSplash({super.key, required this.child});

  /// Dark icon for the light theme, white icon for the dark theme (the same
  /// pair the native splash screen uses).
  static const String darkIcon = 'lib/assets/icons/app_icon_dark.png';
  static const String whiteIcon = 'lib/assets/icons/app_icon_white.png';

  /// The icon files are drawn on a square canvas of this size (logical px),
  /// which is how big the native splash screen shows them.
  static const double iconCanvas = 288;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  bool _done = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final reduce = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    if (reduce) {
      _done = true;
      return;
    }
    _controller.forward().whenComplete(() {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Load both icons before the first frame, so the icon does not blink.
    if (!_loaded && !_done) {
      _loaded = true;
      precacheImage(const AssetImage(StartupSplash.darkIcon), context);
      precacheImage(const AssetImage(StartupSplash.whiteIcon), context);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _phase(double t, double start, double length, Curve curve) =>
      curve.transform(((t - start) / length).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final p = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final icon = isDark ? StartupSplash.whiteIcon : StartupSplash.darkIcon;

    return Stack(
      children: [
        widget.child,
        // Taps are blocked while the splash is on screen.
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              // 1. the icon settles upwards and gets a little smaller
              final settle = _phase(t, 0.12, 0.38, Curves.easeOutCubic);
              // 2. the name appears underneath
              final nameIn = _phase(t, 0.30, 0.35, Curves.easeOutCubic);
              // 3. everything fades into the app
              final fadeOut = 1 - _phase(t, 0.80, 0.20, Curves.easeIn);

              return Opacity(
                opacity: fadeOut,
                child: ColoredBox(
                  color: p.page,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.translate(
                        offset: Offset(0, -20 * settle),
                        child: Transform.scale(
                          scale: 1 - 0.08 * settle,
                          child: Image.asset(
                            icon,
                            width: StartupSplash.iconCanvas,
                            height: StartupSplash.iconCanvas,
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
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
