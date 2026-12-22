import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../logic/money_format.dart';
import '../logic/report_math.dart';
import '../logic/report_text.dart';
import '../providers/expense_provider.dart';
import '../services/pdf_service.dart';
import '../widgets/reports/report_bars.dart';
import '../widgets/help_button.dart';
import '../theme/app_colors.dart';

/// Weekly / monthly / yearly report: totals, comparison with the previous
/// period, charts, categories, biggest expenses, wallets. Can be shared as
/// text (works in Burmese) or as a PDF (English).
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.month;
  DateTime _anchor = DateTime.now();

  bool get _isCurrent {
    final next = ReportMath.periodStart(
      _period,
      ReportMath.shift(_period, _anchor, 1),
    );
    return next.isAfter(DateTime.now());
  }

  String _rangeLabel(PeriodReport r) {
    switch (r.period) {
      case ReportPeriod.week:
        return '${DateFormat('MMM dd').format(r.start)} - ${DateFormat('MMM dd, yyyy').format(r.end)}';
      case ReportPeriod.month:
        return DateFormat('MMMM yyyy').format(r.start);
      case ReportPeriod.year:
        return '${r.start.year}';
    }
  }

  Future<void> _shareText(ExpenseProvider p, PeriodReport r) async {
    final text = ReportText.compose(
      r,
      t: p.t,
      money: MoneyFormat(
        p.currencySymbol,
      ), // a shared report shows real numbers
      date: (d) => DateFormat('MMM dd, yyyy').format(d),
    );
    await SharePlus.instance.share(ShareParams(text: text));
  }

  Widget _card(Widget child, bool isDark) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.cardOf(isDark),
      border: Border.all(color: AppColors.forDark(isDark).line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
    ),
  );

  Widget _stat(
    String label,
    String value, {
    String? sub,
    Color? subColor,
    Color? color,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          if (sub != null)
            Text(sub, style: TextStyle(fontSize: 11, color: subColor)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Provider.of<ExpenseProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final f = p.moneyFormat;
    final r = p.reportFor(_period, _anchor);
    String pct(double v) => '${v >= 0 ? '+' : '-'}${v.abs().round()}%';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          p.t('Reports'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        actions: [
          const HelpButton(chapter: 'reports'),
          IconButton(
            tooltip: p.t('Share as text'),
            icon: const Icon(CupertinoIcons.text_bubble),
            onPressed: r.isEmpty ? null : () => _shareText(p, r),
          ),
          IconButton(
            tooltip: p.t('Share as PDF'),
            icon: const Icon(CupertinoIcons.doc_richtext),
            onPressed: r.isEmpty
                ? null
                : () => PdfService.exportPeriodReport(r, p.currencySymbol),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<ReportPeriod>(
              groupValue: _period,
              children: {
                ReportPeriod.week: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(p.t('Week')),
                ),
                ReportPeriod.month: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(p.t('Month')),
                ),
                ReportPeriod.year: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(p.t('Year')),
                ),
              },
              onValueChanged: (v) => setState(() {
                _period = v ?? ReportPeriod.month;
                _anchor = DateTime.now();
              }),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: p.t('Previous'),
                icon: const Icon(CupertinoIcons.chevron_left),
                onPressed: () => setState(
                  () => _anchor = ReportMath.shift(_period, _anchor, -1),
                ),
              ),
              Text(
                _rangeLabel(r),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              IconButton(
                tooltip: p.t('Next'),
                icon: const Icon(CupertinoIcons.chevron_right),
                onPressed: _isCurrent
                    ? null
                    : () => setState(
                        () => _anchor = ReportMath.shift(_period, _anchor, 1),
                      ),
              ),
            ],
          ),
          if (r.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(
                  p.t('No transactions in this period.'),
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            )
          else ...[
            _card(
              Column(
                children: [
                  Row(
                    children: [
                      _stat(
                        p.t('Income'),
                        f.format(r.income),
                        color: AppColors.positive,
                        sub: r.incomeChangePct == null
                            ? null
                            : pct(r.incomeChangePct!),
                        subColor: Colors.grey,
                      ),
                      _stat(
                        p.t('Expense'),
                        f.format(r.expense),
                        color: AppColors.negative,
                        sub: r.expenseChangePct == null
                            ? null
                            : pct(r.expenseChangePct!),
                        // spending more than before is the thing to notice
                        subColor: (r.expenseChangePct ?? 0) > 0
                            ? AppColors.negative
                            : AppColors.positive,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _stat(p.t('Net'), f.format(r.net)),
                      _stat(
                        p.t('Savings rate'),
                        r.savingsRate == null
                            ? '-'
                            : '${r.savingsRate!.round()}%',
                      ),
                    ],
                  ),
                ],
              ),
              isDark,
            ),
            _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _heading(
                    p.t(
                      r.period == ReportPeriod.year
                          ? 'Spending per month'
                          : 'Spending per day',
                    ),
                  ),
                  ReportBars(report: r),
                  if (r.period != ReportPeriod.year && r.elapsedDays > 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      '${p.t('Average per day')}: ${f.format(r.averagePerDay)}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    Text(
                      '${p.t('Days without spending')}: ${r.noSpendDays}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                  if (r.biggest != null)
                    Text(
                      '${p.t(r.period == ReportPeriod.year ? 'Highest month' : 'Highest day')}: '
                      '${DateFormat(r.period == ReportPeriod.year ? 'MMMM' : 'MMM dd').format(r.biggest!.start)} '
                      '(${f.format(r.biggest!.expense)})',
                      style: const TextStyle(fontSize: 13),
                    ),
                ],
              ),
              isDark,
            ),
            if (r.categories.isNotEmpty)
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading(p.t('Top categories')),
                    for (final c in r.categories.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(p.t(c.name))),
                                Text(
                                  '${f.format(c.amount)}  ${c.share.round()}%',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              value: (c.share / 100).clamp(0.0, 1.0),
                              minHeight: 6,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                isDark,
              ),
            if (r.topExpenses.isNotEmpty)
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading(p.t('Biggest expenses')),
                    for (final e in r.topExpenses)
                      Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(e.title),
                          subtitle: Text(
                            '${DateFormat('MMM dd').format(e.date)} • ${p.t(e.category)}',
                          ),
                          trailing: Text(
                            f.format(e.amount),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                  ],
                ),
                isDark,
              ),
            if (r.wallets.isNotEmpty)
              _card(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading(p.t('Wallets')),
                    for (final w in r.wallets)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(child: Text(w.name)),
                            Text(
                              '+ ${f.format(w.income)}   - ${f.format(w.expense)}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                isDark,
              ),
          ],
        ],
      ),
    );
  }
}
