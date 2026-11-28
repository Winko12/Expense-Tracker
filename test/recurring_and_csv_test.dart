import 'package:expense_tracker/logic/csv_parse.dart';
import 'package:expense_tracker/logic/recurring_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RecurringMath', () {
    test('monthly keeps anchor day', () {
      final start = DateTime(2026, 1, 31);
      expect(
        RecurringMath.occurrence(start, RecurringMath.monthly, 1),
        DateTime(2026, 2, 28),
      );
      expect(
        RecurringMath.occurrence(start, RecurringMath.monthly, 2),
        DateTime(2026, 3, 31),
      );
    });
    test('weekly steps by 7 days', () {
      expect(
        RecurringMath.occurrence(
          DateTime(2026, 1, 30),
          RecurringMath.weekly,
          1,
        ),
        DateTime(2026, 2, 6),
      );
    });
    test('due dates catch up missed periods', () {
      final due = RecurringMath.dueDates(
        start: DateTime(2026, 1, 15),
        frequency: RecurringMath.monthly,
        lastGenerated: DateTime(2026, 1, 15),
        now: DateTime(2026, 4, 20),
      );
      expect(due.length, 3);
      expect(due.first, DateTime(2026, 2, 15));
      expect(due.last, DateTime(2026, 4, 15));
    });
    test('nothing due before start / after generated', () {
      expect(
        RecurringMath.dueDates(
          start: DateTime(2026, 6, 1),
          frequency: RecurringMath.monthly,
          lastGenerated: null,
          now: DateTime(2026, 5, 1),
        ),
        isEmpty,
      );
      expect(
        RecurringMath.dueDates(
          start: DateTime(2026, 1, 1),
          frequency: RecurringMath.weekly,
          lastGenerated: DateTime(2026, 1, 8),
          now: DateTime(2026, 1, 10),
        ),
        isEmpty,
      );
    });
    test('first run includes the start date when due', () {
      final due = RecurringMath.dueDates(
        start: DateTime(2026, 1, 1),
        frequency: RecurringMath.monthly,
        lastGenerated: null,
        now: DateTime(2026, 1, 1),
      );
      expect(due.length, 1);
    });
    test('next occurrence is after today', () {
      expect(
        RecurringMath.nextOccurrence(
          start: DateTime(2026, 1, 15),
          frequency: RecurringMath.monthly,
          now: DateTime(2026, 3, 15),
        ),
        DateTime(2026, 4, 15),
      );
    });
  });

  group('parseCsv', () {
    test('simple rows and CRLF', () {
      expect(parseCsv('a,b\r\n1,2\r\n'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });
    test('quoted comma, quote and newline', () {
      final rows = parseCsv('t,n\n"a, b","say ""hi""\nline2"\n');
      expect(rows[1][0], 'a, b');
      expect(rows[1][1], 'say "hi"\nline2');
    });
    test('BOM, empty fields and no trailing newline', () {
      final rows = parseCsv('\uFEFFa,b,c\n1,,3');
      expect(rows[0][0], 'a');
      expect(rows[1], ['1', '', '3']);
    });
    test('blank lines ignored', () {
      expect(parseCsv('a\n\nb\n').length, 2);
    });
  });
}
