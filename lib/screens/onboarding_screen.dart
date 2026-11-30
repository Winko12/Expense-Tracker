import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import 'guide_screen.dart';

/// First-run tour (3 pages). Skipped for people who already have data.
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
    final last = _page == _pages.length - 1;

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
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final (icon, title, body) = _pages[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 96, color: const Color(0xFF34C759)),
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
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? const Color(0xFF34C759) : Colors.grey,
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
}
