import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../logic/report_math.dart';
import '../../theme/app_colors.dart';

/// Income and expense bars of a report (days for a week / month, months for
/// a year).
class ReportBars extends StatelessWidget {
  final PeriodReport report;
  const ReportBars({super.key, required this.report});

  static const Color _income = AppColors.positive;
  static const Color _expense = AppColors.negative;

  @override
  Widget build(BuildContext context) {
    final series = report.series;
    var maxValue = 1.0;
    for (final p in series) {
      if (p.income > maxValue) maxValue = p.income;
      if (p.expense > maxValue) maxValue = p.expense;
    }
    final many = series.length > 14;
    final rodWidth = many ? 3.0 : 8.0;

    String label(int i) {
      final d = series[i].start;
      switch (report.period) {
        case ReportPeriod.week:
          return DateFormat('E').format(d);
        case ReportPeriod.month:
          return (i == 0 || (i + 1) % 5 == 0) ? '${d.day}' : '';
        case ReportPeriod.year:
          return DateFormat('MMM').format(d);
      }
    }

    return SizedBox(
      height: 180,
      child: BarChart(
        BarChartData(
          maxY: maxValue * 1.15,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final i = value.toInt();
                  if (i < 0 || i >= series.length) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    space: 6,
                    child: Text(
                      label(i),
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < series.length; i++)
              BarChartGroupData(
                x: i,
                barsSpace: many ? 1 : 3,
                barRods: [
                  BarChartRodData(
                    toY: series[i].income,
                    color: _income,
                    width: rodWidth,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  BarChartRodData(
                    toY: series[i].expense,
                    color: _expense,
                    width: rodWidth,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
