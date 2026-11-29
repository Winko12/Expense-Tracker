import 'dart:io';

import 'package:expense_tracker/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every literal passed to `t('...')` must have a Burmese translation,
/// otherwise Burmese users see English text.
void main() {
  test('every t("...") string in lib/ has a Burmese translation', () {
    // t('...') and tf('...', {...}), also with a ternary inside.
    final direct = RegExp(r'''\btf?\(\s*'((?:[^'\\]|\\.)*)'\s*[,)]''');
    final ternary = RegExp(
      r'''\btf?\([^()]*?\?\s*'((?:[^'\\]|\\.)*)'\s*:\s*'((?:[^'\\]|\\.)*)'\s*[,)]''',
    );
    final missing = <String>{};

    void check(String key, String file) {
      if (key.contains(r'$')) return; // interpolated, cannot be looked up
      final unescaped = key.replaceAll(r"\'", "'");
      if (!AppStrings.hasTranslation(unescaped)) {
        missing.add('$unescaped   ($file)');
      }
    }

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.contains('l10n')) continue;
      final text = entity.readAsStringSync();
      for (final m in direct.allMatches(text)) {
        check(m.group(1)!, entity.path);
      }
      for (final m in ternary.allMatches(text)) {
        check(m.group(1)!, entity.path);
        check(m.group(2)!, entity.path);
      }
    }
    expect(missing.toList()..sort(), isEmpty);
  });

  test('no translation is empty', () {
    expect(AppStrings.tr('Save', true).trim().isNotEmpty, isTrue);
    expect(AppStrings.tr('Some unknown key', true), 'Some unknown key');
    expect(AppStrings.tr('Save', false), 'Save');
  });
}
