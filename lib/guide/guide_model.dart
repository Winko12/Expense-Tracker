/// A text in both languages. The guide keeps its own bilingual texts (instead
/// of the UI dictionary) because every page is long prose.
class Bi {
  final String en;
  final String my;
  const Bi(this.en, this.my);

  String of(bool burmese) => burmese ? my : en;
}

/// Where a "Try it" button takes the reader.
enum TryTarget {
  tabHome,
  tabStats,
  tabDebts,
  tabBudget,
  tabSettings,
  addTransaction,
  wallets,
  categories,
  categoryBudgets,
  recurring,
  goals,
  templates,
  reports,
}

class GuidePage {
  /// Name of an icon (mapped to a real icon in the UI layer).
  final String icon;
  final Bi title;
  final Bi body;

  /// Numbered "How to" steps (may be empty).
  final List<Bi> steps;
  final Bi? tip;
  final TryTarget? tryIt;

  const GuidePage({
    required this.icon,
    required this.title,
    required this.body,
    this.steps = const [],
    this.tip,
    this.tryIt,
  });
}

class GuideChapter {
  final String id;
  final String icon;
  final Bi title;
  final Bi summary;
  final List<GuidePage> pages;

  const GuideChapter({
    required this.id,
    required this.icon,
    required this.title,
    required this.summary,
    required this.pages,
  });

  /// True if [query] appears in the chapter (title, summary or any page).
  bool matches(String query, bool burmese) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    bool has(Bi b) => b.of(burmese).toLowerCase().contains(q);
    if (has(title) || has(summary)) return true;
    for (final p in pages) {
      if (has(p.title) || has(p.body)) return true;
      if (p.steps.any(has)) return true;
      if (p.tip != null && has(p.tip!)) return true;
    }
    return false;
  }
}
