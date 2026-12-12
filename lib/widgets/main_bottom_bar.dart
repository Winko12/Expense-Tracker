import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Bottom bar: Home · Stats · (+) · Debts · Budget.
///
/// The big middle button always adds something (a transaction, or a debt when
/// the Debts tab is open). Settings is opened from the gear on Home.
///
/// Screen numbers match MainScreen: 0 Home, 1 Stats, 2 Debts, 3 Budget,
/// 4 Settings (no button here, so nothing is highlighted on that screen).
class MainBottomBar extends StatelessWidget {
  final int currentScreen;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final String addLabel;
  final String homeLabel;
  final String statsLabel;
  final String debtsLabel;
  final String budgetLabel;

  const MainBottomBar({
    super.key,
    required this.currentScreen,
    required this.onSelect,
    required this.onAdd,
    required this.addLabel,
    required this.homeLabel,
    required this.statsLabel,
    required this.debtsLabel,
    required this.budgetLabel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget item(
      int screen,
      IconData icon,
      IconData selectedIcon,
      String label,
    ) {
      final selected = currentScreen == screen;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onSelect(screen),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? scheme.primary.withValues(alpha: 0.18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    selected ? selectedIcon : icon,
                    size: 24,
                    color: selected ? scheme.primary : Colors.grey,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? scheme.primary : Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              item(
                0,
                CupertinoIcons.home,
                CupertinoIcons.house_fill,
                homeLabel,
              ),
              item(
                1,
                CupertinoIcons.chart_pie,
                CupertinoIcons.chart_pie_fill,
                statsLabel,
              ),
              Expanded(
                child: Center(
                  child: Semantics(
                    button: true,
                    label: addLabel,
                    child: GestureDetector(
                      onTap: onAdd,
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: scheme.primary.withValues(alpha: 0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(
                          CupertinoIcons.add,
                          color: scheme.onPrimary,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              item(
                2,
                CupertinoIcons.person_2,
                CupertinoIcons.person_2_fill,
                debtsLabel,
              ),
              item(
                3,
                CupertinoIcons.creditcard,
                CupertinoIcons.creditcard_fill,
                budgetLabel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
