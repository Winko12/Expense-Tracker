import 'package:expense_tracker/services/app_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(AppLog.clear);

  test('keeps the kind of error and a short message', () {
    expect(AppLog.isEmpty, isTrue);
    AppLog.error('reminder', const FormatException('Bad time'));
    final text = AppLog.dump();
    expect(text, contains('[reminder]'));
    expect(text, contains('FormatException'));
    expect(text, contains('Bad time'));
  });

  test('hides database details, which can hold amounts and titles', () {
    AppLog.error('save', Exception("sql 'INSERT ...' args [Lunch, 4500]"));
    final text = AppLog.dump();
    expect(text, isNot(contains('Lunch')));
    expect(text, isNot(contains('4500')));
    expect(text, contains('(details hidden)'));
  });

  test('keeps only the latest 100 lines', () {
    for (var i = 0; i < 120; i++) {
      AppLog.error('loop', StateError('n$i'));
    }
    final lines = AppLog.dump().split('\n');
    expect(lines.length, 100);
    expect(lines.first, contains('n20'));
    expect(lines.last, contains('n119'));
  });
}
