import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import 'guide_screen.dart';
import '../theme/app_colors.dart';

/// First-run tour (3 pages + choosing Simple or Full). Skipped for people who already have data.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    (
      CupertinoIcons.money_dollar_circle_fill,
      'Welcome',
      'Record income and expenses in seconds.',
    ),
    (
      CupertinoIcons.chart_pie_fill,
      'Plan your month',
      'Set a budget cycle, category limits and savings goals, and see a safe amount to spend each day.',
    ),
    (
      CupertinoIcons.lock_shield_fill,
      'Private by design',
      'Your data stays on this phone, encrypted. Export a backup from Settings to keep it safe.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);
    final total = _pages.length + 1;
    final last = _page == _pages.length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: provider.toggleLanguage,
                    child: Text(provider.isBurmese ? 'English' : 'မြန်မာ'),
                  ),
                  TextButton(
                    onPressed: provider.completeOnboarding,
                    child: Text(provider.t('Skip')),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: total,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  if (i == _pages.length) return _modePage(provider);
                  final (icon, title, body) = _pages[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 96, color: AppColors.positive),
                        const SizedBox(height: 32),
                        Text(
                          provider.t(title),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          provider.t(body),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, height: 1.5),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < total; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? AppColors.positive : Colors.grey,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            if (last)
              TextButton.icon(
                onPressed: () {
                  provider.completeOnboarding();
                  // the app is now showing; open the guide on top of it
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    final nav = Navigator.maybeOf(context);
                    nav?.push(
                      CupertinoPageRoute(builder: (_) => const GuideScreen()),
                    );
                  });
                },
                icon: const Icon(CupertinoIcons.book),
                label: Text(provider.t('Open User Guide')),
              ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (last) {
                      provider.completeOnboarding();
                    } else {
                      _controller.nextPage(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: Text(provider.t(last ? 'Get Started' : 'Continue')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Last page: pick Simple or Full. It can be changed later in Settings.
  Widget _modePage(ExpenseProvider provider) {
    Widget option({
      required bool simple,
      required IconData icon,
      required String title,
      required String body,
    }) {
      final selected = provider.simpleMode == simple;
      return GestureDetector(
        onTap: () => provider.setSimpleMode(simple),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.positive : Colors.grey,
              width: selected ? 2.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 34, color: AppColors.positive),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider.t(title),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      provider.t(body),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  CupertinoIcons.checkmark_circle_fill,
                  color: AppColors.positive,
                ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            provider.t('How do you want to use it?'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            provider.t('You can change this any time in Settings.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
          ),
          const SizedBox(height: 28),
          option(
            simple: true,
            icon: CupertinoIcons.sparkles,
            title: 'Simple',
            body: 'Record your spending and see how much you can spend today.',
          ),
          const SizedBox(height: 14),
          option(
            simple: false,
            icon: CupertinoIcons.square_grid_2x2_fill,
            title: 'Full',
            body: 'Also budgets, goals, debts, wallets and reports on Home.',
          ),
        ],
      ),
    );
  }
}
