import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../guide/guide_content.dart';
import '../providers/expense_provider.dart';
import '../screens/guide_chapter_screen.dart';

/// A "?" button that opens the guide chapter that explains the current screen.
class HelpButton extends StatelessWidget {
  final String chapter;
  const HelpButton({super.key, required this.chapter});

  @override
  Widget build(BuildContext context) {
    final target = guideChapterById(chapter);
    if (target == null) return const SizedBox.shrink();
    final p = context.read<ExpenseProvider>();
    return IconButton(
      tooltip: p.t('Help'),
      icon: const Icon(CupertinoIcons.question_circle),
      onPressed: () => Navigator.push(
        context,
        CupertinoPageRoute(
          builder: (_) => GuideChapterScreen(chapter: target, startPage: 0),
        ),
      ),
    );
  }
}
