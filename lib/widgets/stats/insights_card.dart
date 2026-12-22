import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../logic/insights.dart';
import '../../providers/expense_provider.dart';
import '../../theme/app_colors.dart';

/// Net worth and a few plain-language observations about the spending.
class InsightsCard extends StatelessWidget {
  final ExpenseProvider provider;

  /// Show the Net Worth line on top (the Analysis screen shows it elsewhere).
  final bool showNetWorth;

  /// How many observations to show.
  final int limit;
  const InsightsCard({
    super.key,
    required this.provider,
    this.showNetWorth = true,
    this.limit = 5,
  });

  String _text(Insight i) {
    final f = provider.moneyFormat;
    String pct(double v) => v.abs().round().toString();
    switch (i.type) {
      case InsightType.projectionRunOut:
        return provider.tf(
          'At this pace your money lasts about {days} more days',
          {'days': '${i.count}'},
        );
      case InsightType.projectionSurplus:
        return provider.tf(
          'At this pace you will have about {amount} left at the end of the cycle',
          {'amount': f.format(i.value)},
        );
      case InsightType.categoryUp:
        return provider.tf(
          '{name}: {pct}% more than the same days last month ({amount} so far)',
          {
            'name': provider.t(i.name),
            'pct': pct(i.value),
            'amount': f.format(i.value2),
          },
        );
      case InsightType.categoryDown:
        return provider.tf(
          '{name}: {pct}% less than the same days last month',
          {'name': provider.t(i.name), 'pct': pct(i.value)},
        );
      case InsightType.weekChange:
        return provider.tf(
          i.value >= 0
              ? 'You spent {pct}% more in the last 7 days than the week before'
              : 'You spent {pct}% less in the last 7 days than the week before',
          {'pct': pct(i.value)},
        );
      case InsightType.unusualExpense:
        return provider.tf(
          '"{name}" ({amount}) is much higher than your usual {usual} for this category',
          {
            'name': i.name,
            'amount': f.format(i.value),
            'usual': f.format(i.value2),
          },
        );
      case InsightType.topCategory:
        return provider.tf('{name} is {pct}% of this month\'s spending', {
          'name': provider.t(i.name),
          'pct': pct(i.value),
        });
      case InsightType.savingsRate:
        return i.value >= 0
            ? provider.tf('You are saving {pct}% of this month\'s income', {
                'pct': pct(i.value),
              })
            : provider.t('You are spending more than you earn this month');
      case InsightType.noSpendDays:
        return provider.tf('{days} days without spending this month', {
          'days': '${i.count}',
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final insights = provider.insights.take(limit).toList();
    if (!showNetWorth && insights.isEmpty) return const SizedBox.shrink();
    final format = provider.moneyFormat;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardOf(isDark),
        border: Border.all(color: AppColors.forDark(isDark).line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showNetWorth)
            Row(
              children: [
                Expanded(
                  child: Text(
                    provider.t('Net Worth'),
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ),
                Text(
                  format.format(provider.netWorth),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          if (insights.isNotEmpty) ...[
            if (showNetWorth) const Divider(height: 24),
            Text(
              provider.t('Insights'),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 8),
            for (final i in insights)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      i.isPositive
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.exclamationmark_circle_fill,
                      size: 18,
                      color: i.isPositive
                          ? AppColors.positive
                          : AppColors.negative,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _text(i),
                        style: const TextStyle(fontSize: 14, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
