import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../providers/expense_provider.dart';
import '../../theme/app_colors.dart';

/// Line chart of one wallet's end-of-month balance (last 6 months).
class WalletTrendCard extends StatefulWidget {
  final ExpenseProvider provider;
  const WalletTrendCard({super.key, required this.provider});

  @override
  State<WalletTrendCard> createState() => _WalletTrendCardState();
}

class _WalletTrendCardState extends State<WalletTrendCard> {
  String? _wallet;

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    final wallets = p.activeWallets;
    if (wallets.isEmpty) return const SizedBox.shrink();
    final selected = wallets.contains(_wallet) ? _wallet! : wallets.first;
    final history = p.walletBalanceHistory(selected, months: 6);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    var minY = history.first.value;
    var maxY = history.first.value;
    for (final e in history) {
      if (e.value < minY) minY = e.value;
      if (e.value > maxY) maxY = e.value;
    }
    final pad = ((maxY - minY).abs() * 0.15).clamp(1.0, double.infinity);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.cardOf(isDark),
        border: Border.all(color: AppColors.forDark(isDark).line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${p.t('Wallet')} • ${p.t('Last 6 Months')}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ),
              DropdownButton<String>(
                value: selected,
                underline: const SizedBox.shrink(),
                items: [
                  for (final w in wallets)
                    DropdownMenuItem(value: w, child: Text(w)),
                ],
                onChanged: (v) => setState(() => _wallet = v),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 160,
            child: LineChart(
              LineChartData(
                minY: minY - pad,
                maxY: maxY + pad,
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
                        if (i < 0 || i >= history.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          space: 6,
                          child: Text(
                            DateFormat('MMM').format(history[i].key),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < history.length; i++)
                        FlSpot(i.toDouble(), history[i].value),
                    ],
                    isCurved: true,
                    color: AppColors.accent,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppColors.accent.withValues(alpha: 0.12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
