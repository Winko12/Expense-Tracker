import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../guide/guide_content.dart';
import '../guide/guide_icons.dart';
import '../guide/guide_model.dart';
import '../providers/expense_provider.dart';
import 'guide_chapter_screen.dart';
import '../theme/app_colors.dart';

/// The user manual: all chapters, search and progress.
class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key});

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  String _query = '';

  void _open(GuideChapter chapter, {int? page}) {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => GuideChapterScreen(chapter: chapter, startPage: page),
      ),
    );
  }

  /// First chapter that is not finished yet (or the first one).
  GuideChapter _continueChapter(ExpenseProvider p) {
    for (final c in guideChapters) {
      if (!p.isGuideDone(c.id)) return c;
    }
    return guideChapters.first;
  }

  @override
  Widget build(BuildContext context) {
    final p = Provider.of<ExpenseProvider>(context);
    final b = p.isBurmese;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final done = p.guideDoneCount;
    final total = guideChapters.length;
    final shown = [
      for (final c in guideChapters)
        if (c.matches(_query, b)) c,
    ];
    final started = done > 0 || guideChapters.any((c) => p.guidePage(c.id) > 0);
    final next = _continueChapter(p);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          p.t('User Guide'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'reset') p.resetGuideProgress();
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'reset', child: Text(p.t('Reset progress'))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.tf('{done} of {total} chapters done', {
                    'done': '$done',
                    'total': '$total',
                  }),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: done / total,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _open(next),
                        icon: const Icon(CupertinoIcons.play_fill, size: 16),
                        label: Text(
                          p.t(
                            started
                                ? 'Continue where you left off'
                                : 'Start from the beginning',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              prefixIcon: const Icon(CupertinoIcons.search),
              hintText: p.t('Search the guide'),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  p.t('No results'),
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            ),
          for (final c in shown)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppColors.cardOf(isDark),
                border: Border.all(color: AppColors.forDark(isDark).line),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  onTap: () => _open(c),
                  leading: CircleAvatar(
                    backgroundColor: scheme.primary.withValues(alpha: 0.12),
                    child: Icon(
                      guideIcon(c.icon),
                      color: scheme.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    c.title.of(b),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    c.summary.of(b),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: p.isGuideDone(c.id)
                      ? const Icon(
                          CupertinoIcons.checkmark_circle_fill,
                          color: AppColors.positive,
                        )
                      : (p.guidePage(c.id) > 0
                            ? Text(
                                '${p.guidePage(c.id) + 1}/${c.pages.length}',
                                style: const TextStyle(color: Colors.grey),
                              )
                            : const Icon(
                                CupertinoIcons.chevron_right,
                                size: 16,
                              )),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
