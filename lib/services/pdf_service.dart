import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../logic/money_format.dart';
import '../logic/report_math.dart';
import '../providers/expense_provider.dart';

class PdfService {
  static Future<void> exportBudgetReport(ExpenseProvider provider) async {
    final pdf = pw.Document();
    // A report you export always shows the real numbers, even in privacy mode.
    final format = MoneyFormat(provider.currencySymbol);

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                'Monthly Budget Report',
                style: pw.TextStyle(
                  fontSize: 28,
                  fontWeight: pw.FontWeight.values[7],
                  color: PdfColors.blue800,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                'Generated on ${DateFormat('MMMM dd, yyyy').format(DateTime.now())}',
                style: const pw.TextStyle(
                  fontSize: 14,
                  color: PdfColors.grey600,
                ),
              ),
              pw.SizedBox(height: 30),
              pw.Container(
                padding: const pw.EdgeInsets.all(20),
                decoration: pw.BoxDecoration(
                  color: provider.realRemainingBalance > 0
                      ? PdfColors.green100
                      : PdfColors.red100,
                  borderRadius: pw.BorderRadius.circular(16),
                ),
                child: pw.Column(
                  children: [
                    pw.Text(
                      'Safe Daily Limit',
                      style: pw.TextStyle(
                        fontSize: 18,
                        color: PdfColors.grey800,
                      ),
                    ),
                    pw.SizedBox(height: 10),
                    pw.Text(
                      format.format(provider.safeDailyLimit),
                      style: pw.TextStyle(
                        fontSize: 36,
                        fontWeight: pw.FontWeight.values[7],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 30),
              pw.Text(
                'Financial Breakdown',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.values[7],
                ),
              ),
              pw.Divider(),
              pw.SizedBox(height: 10),
              _buildPdfRow(
                'Total Income',
                format.format(provider.realCurrentMonthIncome),
              ),
              _buildPdfRow(
                'Locked Savings',
                '- ${format.format(provider.lockedSavings)}',
              ),
              _buildPdfRow(
                'Spendable Income',
                format.format(provider.spendableIncome),
                isBold: true,
              ),
              pw.SizedBox(height: 10),
              _buildPdfRow(
                'Total Expenses',
                '- ${format.format(provider.realCurrentMonthExpense)}',
              ),
              _buildPdfRow(
                'Remaining Balance',
                format.format(provider.realRemainingBalance),
                isBold: true,
              ),
              pw.SizedBox(height: 10),
              _buildPdfRow(
                'Today Spent',
                format.format(provider.todayExpense),
                isBold: true,
              ),
              _buildPdfRow(
                'Remaining Days',
                '${provider.effectiveRemainingDays} Days',
              ),
            ],
          );
        },
      ),
    );
    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'Budget_Report.pdf',
    );
  }

  /// Text the built-in PDF font can draw (Latin only). Burmese names would
  /// come out as blanks, so they are shown as '?'.
  static String _latin(String text) =>
      String.fromCharCodes(text.runes.map((r) => r <= 0xFF ? r : 0x3F));

  /// Weekly / monthly / yearly report as a PDF (English labels).
  static Future<void> exportPeriodReport(
    PeriodReport r,
    String currencySymbol,
  ) async {
    final pdf = pw.Document();
    final money = MoneyFormat(currencySymbol);
    final dateFormat = DateFormat('MMM dd, yyyy');
    final title = switch (r.period) {
      ReportPeriod.week => 'Weekly Report',
      ReportPeriod.month => 'Monthly Report',
      ReportPeriod.year => 'Yearly Report',
    };
    String pct(double v) => '${v >= 0 ? '+' : '-'}${v.abs().round()}%';

    var maxBar = 1.0;
    for (final p in r.series) {
      if (p.expense > maxBar) maxBar = p.expense;
      if (p.income > maxBar) maxBar = p.income;
    }
    const barArea = 90.0;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 26,
              fontWeight: pw.FontWeight.values[7],
              color: PdfColors.blue800,
            ),
          ),
          pw.Text(
            '${dateFormat.format(r.start)} - ${dateFormat.format(r.end)}',
            style: const pw.TextStyle(fontSize: 13, color: PdfColors.grey600),
          ),
          pw.SizedBox(height: 18),
          _buildPdfRow('Income', money.format(r.income)),
          _buildPdfRow('Expense', '- ${money.format(r.expense)}'),
          _buildPdfRow('Net', money.format(r.net), isBold: true),
          if (r.savingsRate != null)
            _buildPdfRow('Savings rate', '${r.savingsRate!.round()}%'),
          if (r.expenseChangePct != null)
            _buildPdfRow(
              'Expense vs previous period',
              pct(r.expenseChangePct!),
            ),
          if (r.period != ReportPeriod.year && r.elapsedDays > 0) ...[
            _buildPdfRow('Average per day', money.format(r.averagePerDay)),
            _buildPdfRow('Days without spending', '${r.noSpendDays}'),
          ],
          pw.SizedBox(height: 18),
          pw.Text(
            r.period == ReportPeriod.year
                ? 'Spending per month'
                : 'Spending per day',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.values[7],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.SizedBox(
            height: barArea + 14,
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                for (final p in r.series)
                  pw.Expanded(
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 1),
                      child: pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.end,
                        children: [
                          pw.Container(
                            height: barArea * p.expense / maxBar,
                            color: PdfColors.red300,
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            r.period == ReportPeriod.year
                                ? DateFormat(
                                    'MMM',
                                  ).format(p.start).substring(0, 1)
                                : '${p.start.day}',
                            style: const pw.TextStyle(fontSize: 6),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (r.categories.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              'Spending by category',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.values[7],
              ),
            ),
            pw.Divider(),
            for (final c in r.categories.take(8))
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                child: pw.Row(
                  children: [
                    pw.SizedBox(
                      width: 110,
                      child: pw.Text(
                        _latin(c.name),
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Container(
                        height: 8,
                        color: PdfColors.grey200,
                        child: pw.Row(
                          children: [
                            if (c.share > 0)
                              pw.Expanded(
                                flex: (c.share * 10).round().clamp(1, 1000),
                                child: pw.Container(color: PdfColors.blue400),
                              ),
                            if (c.share < 100)
                              pw.Expanded(
                                flex: ((100 - c.share) * 10).round().clamp(
                                  1,
                                  1000,
                                ),
                                child: pw.SizedBox(),
                              ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(
                      width: 120,
                      child: pw.Text(
                        '${money.format(c.amount)} (${c.share.round()}%)',
                        textAlign: pw.TextAlign.right,
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (r.topExpenses.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              'Biggest expenses',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.values[7],
              ),
            ),
            pw.Divider(),
            for (final e in r.topExpenses)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '${DateFormat('MMM dd').format(e.date)}  ${_latin(e.title)}',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                    pw.Text(
                      money.format(e.amount),
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
          ],
          if (r.wallets.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              'Wallets',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.values[7],
              ),
            ),
            pw.Divider(),
            for (final w in r.wallets)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      _latin(w.name),
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                    pw.Text(
                      '+ ${money.format(w.income)}   - ${money.format(w.expense)}',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
          ],
          pw.SizedBox(height: 24),
          pw.Text(
            'Generated on ${DateFormat('MMMM dd, yyyy').format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
          ),
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename:
          '${title.replaceAll(' ', '_')}_${r.start.year}-${r.start.month.toString().padLeft(2, '0')}-${r.start.day.toString().padLeft(2, '0')}.pdf',
    );
  }

  static pw.Widget _buildPdfRow(
    String title,
    String value, {
    bool isBold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: isBold
                  ? pw.FontWeight.values[7]
                  : pw.FontWeight.values[4],
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: isBold
                  ? pw.FontWeight.values[7]
                  : pw.FontWeight.values[4],
            ),
          ),
        ],
      ),
    );
  }
}
