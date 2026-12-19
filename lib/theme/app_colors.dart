import 'package:flutter/material.dart';

/// Every colour of the app lives in this file.
///
/// Four roles only:
///  - primary: Ink blue. Buttons, selected chips, the one coloured card
///    (the "hero") on a screen.
///  - positive: money coming in.
///  - negative: money going out, over a limit, errors.
///  - neutral: page, card, lines and text. Everything else.
///
/// Surfaces are flat: no gradients, no shadows.
class AppPalette {
  final Color page;
  final Color card;
  final Color line;
  final Color text;
  final Color muted;

  /// Fill for buttons and the hero card (text on it uses [onPrimary]).
  final Color primary;
  final Color onPrimary;

  /// Blue used for text and icons on the page / card (links, "See all").
  final Color link;

  /// Soft blue background for tonal buttons.
  final Color tonal;

  const AppPalette({
    required this.page,
    required this.card,
    required this.line,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.link,
    required this.tonal,
  });
}

class AppColors {
  const AppColors._();

  /// The brand colour.
  static const ink = Color(0xFF1E3A8A);

  // These three read well on both the light and the dark surfaces
  // (about 4:1 on each), so they are plain constants: no context needed.
  static const positive = Color(0xFF1A8F4C);
  static const negative = Color(0xFFDC3F45);
  static const accent = Color(0xFF4178E6);

  static const light = AppPalette(
    page: Color(0xFFF6F7F9),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFE5E7EB),
    text: Color(0xFF111827),
    muted: Color(0xFF6B7280),
    primary: ink,
    onPrimary: Color(0xFFFFFFFF),
    link: ink,
    tonal: Color(0xFFE7EBF8),
  );

  static const dark = AppPalette(
    page: Color(0xFF0E1116),
    card: Color(0xFF171B22),
    line: Color(0xFF232833),
    text: Color(0xFFF3F4F6),
    muted: Color(0xFF9CA3AF),
    primary: Color(0xFF3A5FD9),
    onPrimary: Color(0xFFFFFFFF),
    link: Color(0xFF93A9F8),
    tonal: Color(0xFF232C4A),
  );

  static AppPalette forDark(bool isDark) => isDark ? dark : light;
  static AppPalette of(BuildContext context) =>
      forDark(Theme.of(context).brightness == Brightness.dark);

  static Color pageOf(bool isDark) => forDark(isDark).page;
  static Color cardOf(bool isDark) => forDark(isDark).card;

  /// The Material colour scheme built from the palette, so buttons, chips,
  /// switches and progress bars follow it without extra code.
  static ColorScheme scheme(Brightness brightness) {
    final p = forDark(brightness == Brightness.dark);
    return ColorScheme.fromSeed(
      seedColor: ink,
      brightness: brightness,
    ).copyWith(
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.link,
      onSecondary: p.card,
      secondaryContainer: p.tonal,
      onSecondaryContainer: p.link,
      surface: p.page,
      onSurface: p.text,
      onSurfaceVariant: p.muted,
      surfaceContainerLowest: p.card,
      surfaceContainerLow: p.card,
      surfaceContainer: p.card,
      surfaceContainerHigh: p.card,
      surfaceContainerHighest: p.card,
      outline: p.muted,
      outlineVariant: p.line,
      error: negative,
    );
  }
}
