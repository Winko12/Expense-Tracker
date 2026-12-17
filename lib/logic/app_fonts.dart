/// The fonts the person can choose in Settings > Fonts.
/// Every font here is bundled with the app (see pubspec.yaml), so it works
/// offline. The ids are what gets saved; the family names must match pubspec.
class FontChoice {
  final String id;

  /// Flutter font family, or null for the phone's own default font.
  final String? family;

  /// Shown in the list (a font name, so it is not translated).
  final String label;

  const FontChoice(this.id, this.family, this.label);
}

class AppFonts {
  const AppFonts._();

  static const String defaultEnglishId = 'sfpro';
  static const String defaultBurmeseId = 'notosans';

  /// Latin letters and digits.
  static const List<FontChoice> english = [
    FontChoice('sfpro', 'SFPro', 'SF Pro'),
    FontChoice('notosans', 'NotoSans', 'Noto Sans'),
    FontChoice('system', null, 'Phone default'),
    FontChoice('PlusJakartaSans', 'PlusJakartaSans', 'Plus Jakarta Sans'),
    FontChoice('Inter', 'Inter', 'Inter'),
    FontChoice('DMSans', 'DMSans', 'DM Sans'),
    FontChoice('IBMPlexSans', 'IBMPlexSans', 'IBM Plex Sans'),
  ];

  /// Burmese letters.
  static const List<FontChoice> burmese = [
    FontChoice('masterpiece', 'MyanmarMasterpieceUni', 'Myanmar Masterpiece'),
    FontChoice('notosans', 'MyanmarNotoSans', 'Noto Sans Myanmar'),
    FontChoice('padauk', 'MyanmarPadauk', 'Padauk'),
    FontChoice('notoserif', 'MyanmarNotoSerif', 'Noto Serif Myanmar'),
    FontChoice('Cherry_Unicode', 'Cherry_Unicode', 'Cherry'),
    FontChoice('Jasmine_Unicode', 'Jasmine_Unicode', 'Jasmine'),
  ];

  /// Text size steps: small, normal, large, extra large.
  static const List<double> scales = [0.9, 1.0, 1.15, 1.3];

  static FontChoice englishById(String? id) =>
      english.firstWhere((f) => f.id == id, orElse: () => english.first);

  static FontChoice burmeseById(String? id) =>
      burmese.firstWhere((f) => f.id == id, orElse: () => burmese.first);

  /// The nearest allowed text size (a bad saved value becomes 1.0).
  static double normalizeScale(Object? value) {
    if (value is! num || value.isNaN) return 1.0;
    var best = scales.first;
    for (final s in scales) {
      if ((s - value).abs() < (best - value).abs()) best = s;
    }
    return best;
  }
}
