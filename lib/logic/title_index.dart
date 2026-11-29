/// What the app learned about a title the user typed before.
class TitleSuggestion {
  final String category;
  final String wallet;
  final bool isExpense;

  /// Amount of the most recent entry with this title.
  final double lastAmount;

  /// How many entries share the title (confidence).
  final int count;

  const TitleSuggestion({
    required this.category,
    required this.wallet,
    required this.isExpense,
    required this.lastAmount,
    required this.count,
  });
}

class _Combo {
  int count = 0;
  DateTime last = DateTime.fromMillisecondsSinceEpoch(0);
}

class _Entry {
  final Map<String, _Combo> combos = {};
  final Map<String, List<Object>> comboParts = {};
  int total = 0;
  double lastAmount = 0;
  DateTime lastDate = DateTime.fromMillisecondsSinceEpoch(0);
}

/// Learns "title -> category + wallet + usual amount" from past entries.
/// Exact title wins, otherwise the most used title that starts with (then
/// contains) the typed text. Pure Dart, O(unique titles) per lookup.
class TitleIndex {
  final Map<String, _Entry> _byTitle = {};

  int get length => _byTitle.length;

  static String normalize(String title) => title.trim().toLowerCase();

  void add({
    required String title,
    required bool isExpense,
    required String category,
    required String wallet,
    required double amount,
    required DateTime date,
  }) {
    final key = normalize(title);
    if (key.isEmpty) return;
    final entry = _byTitle.putIfAbsent(key, _Entry.new);
    final comboKey = '$isExpense|$category|$wallet';
    final combo = entry.combos.putIfAbsent(comboKey, _Combo.new);
    entry.comboParts[comboKey] = [isExpense, category, wallet];
    combo.count++;
    if (date.isAfter(combo.last)) combo.last = date;
    entry.total++;
    if (!date.isBefore(entry.lastDate)) {
      entry.lastDate = date;
      entry.lastAmount = amount;
    }
  }

  TitleSuggestion? suggest(String input) {
    final q = normalize(input);
    if (q.isEmpty) return null;

    var entry = _byTitle[q];
    if (entry == null && q.length >= 2) {
      entry = _best((k) => k.startsWith(q));
    }
    if (entry == null && q.length >= 3) {
      entry = _best((k) => k.contains(q));
    }
    if (entry == null) return null;

    String? bestKey;
    _Combo? best;
    entry.combos.forEach((key, combo) {
      if (best == null ||
          combo.count > best!.count ||
          (combo.count == best!.count && combo.last.isAfter(best!.last))) {
        bestKey = key;
        best = combo;
      }
    });
    final parts = entry.comboParts[bestKey]!;
    return TitleSuggestion(
      isExpense: parts[0] as bool,
      category: parts[1] as String,
      wallet: parts[2] as String,
      lastAmount: entry.lastAmount,
      count: entry.total,
    );
  }

  _Entry? _best(bool Function(String key) test) {
    _Entry? best;
    _byTitle.forEach((key, e) {
      if (!test(key)) return;
      if (best == null ||
          e.total > best!.total ||
          (e.total == best!.total && e.lastDate.isAfter(best!.lastDate))) {
        best = e;
      }
    });
    return best;
  }
}
