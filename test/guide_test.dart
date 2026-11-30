import 'dart:io';

import 'package:expense_tracker/guide/guide_content.dart';
import 'package:expense_tracker/guide/guide_model.dart';
import 'package:expense_tracker/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

Iterable<Bi> _allTexts() sync* {
  for (final c in guideChapters) {
    yield c.title;
    yield c.summary;
    for (final p in c.pages) {
      yield p.title;
      yield p.body;
      yield* p.steps;
      if (p.tip != null) yield p.tip!;
    }
  }
}

bool _hasBurmese(String s) => s.runes.any((r) => r >= 0x1000 && r <= 0x109F);

void main() {
  test('chapters are well formed', () {
    final ids = guideChapters.map((c) => c.id).toList();
    expect(ids.toSet().length, ids.length); // unique
    expect(guideChapters.length >= 12, isTrue);
    for (final c in guideChapters) {
      expect(c.pages.isNotEmpty, isTrue);
      expect(guideChapterById(c.id), isNotNull);
    }
    expect(guideChapterById('no-such-chapter'), isNull);
  });

  test('every text exists in both languages', () {
    for (final t in _allTexts()) {
      expect(t.en.trim().isNotEmpty, isTrue);
      expect(t.my.trim().isNotEmpty, isTrue);
      expect(_hasBurmese(t.my), isTrue); // really Burmese, not a copy
    }
  });

  test('Burmese button names match the app\'s own translations', () {
    // When the English text says "Manage Wallets" the Burmese text has to use
    // the same words the app shows on that screen.
    final quoted = RegExp(r'"([^"]+)"');
    final problems = <String>[];
    for (final t in _allTexts()) {
      for (final m in quoted.allMatches(t.en)) {
        final label = m.group(1)!;
        if (!AppStrings.hasTranslation(label)) continue;
        final mine = AppStrings.tr(label, true);
        if (!t.my.contains(mine)) {
          problems.add(
            '"$label" -> "$mine" missing in: ${t.my.substring(0, t.my.length.clamp(0, 50))}',
          );
        }
      }
    }
    expect(problems, isEmpty);
  });

  test('every HelpButton points at an existing chapter', () {
    final pattern = RegExp(
      r'''HelpButton\(\s*chapter:\s*(?:[^'":]*\?\s*)?'([a-z]+)'(?:\s*:\s*'([a-z]+)')?''',
    );
    var found = 0;
    for (final f in Directory("lib").listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      for (final m in pattern.allMatches(f.readAsStringSync())) {
        for (final g in [m.group(1), m.group(2)]) {
          if (g == null) continue;
          found++;
          expect(guideChapterById(g), isNotNull);
        }
      }
    }
    expect(found >= 8, isTrue);
  });

  test('search finds chapters in either language', () {
    final debts = guideChapterById('debts')!;
    expect(debts.matches('split', false), isTrue);
    expect(debts.matches('ဘီလ်ခွဲ', true), isTrue);
    expect(debts.matches('zzzz-not-there', false), isFalse);
    expect(debts.matches('', true), isTrue);
  });

  test('every Try it target is a known screen', () {
    final used = <TryTarget>{};
    for (final c in guideChapters) {
      for (final p in c.pages) {
        if (p.tryIt != null) used.add(p.tryIt!);
      }
    }
    expect(used.length >= 8, isTrue);
  });
}
