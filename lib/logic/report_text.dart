import 'money_format.dart';
import 'report_math.dart';

/// Plain-text version of a report (for sharing in a chat). Translation and
/// date formatting are passed in, so it works in Burmese too.
class ReportText {
  const ReportText._();

  static String compose(
    PeriodReport r, {
    required String Function(String) t,
    required MoneyFormat money,
    required String Function(DateTime) date,
  }) {
    final title = switch (r.period) {
      ReportPeriod.week => t('Weekly Report'),
      ReportPeriod.month => t('Monthly Report'),
      ReportPeriod.year => t('Yearly Report'),
    };
    String pct(double v) => '${v >= 0 ? '+' : '-'}${v.abs().round()}%';
    final b = StringBuffer()
      ..writeln('$title  (${date(r.start)} - ${date(r.end)})')
      ..writeln()
      ..writeln('${t('Income')}: ${money.format(r.income)}')
      ..writeln('${t('Expense')}: ${money.format(r.expense)}')
      ..writeln('${t('Net')}: ${money.format(r.net)}');
    final rate = r.savingsRate;
    if (rate != null) b.writeln('${t('Savings rate')}: ${rate.round()}%');
    final change = r.expenseChangePct;
    if (change != null) {
      b.writeln('${t('Expense vs previous period')}: ${pct(change)}');
    }
    if (r.categories.isNotEmpty) {
      b
        ..writeln()
        ..writeln('${t('Top categories')}:');
      for (final c in r.categories.take(5)) {
        b.writeln(
          '- ${t(c.name)}: ${money.format(c.amount)} (${c.share.round()}%)',
        );
      }
    }
    if (r.topExpenses.isNotEmpty) {
      final top = r.topExpenses.first;
      b
        ..writeln()
        ..writeln(
          '${t('Biggest expense')}: ${top.title} (${money.format(top.amount)})',
        );
    }
    if (r.period != ReportPeriod.year && r.elapsedDays > 0) {
      b.writeln('${t('Average per day')}: ${money.format(r.averagePerDay)}');
      b.writeln('${t('Days without spending')}: ${r.noSpendDays}');
    }
    return b.toString().trimRight();
  }
}
