import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../guide/guide_content.dart';
import '../guide/guide_icons.dart';
import '../guide/guide_model.dart';
import '../guide/try_navigator.dart';
import '../providers/expense_provider.dart';

/// One chapter of the user guide, page by page.
class GuideChapterScreen extends StatefulWidget {
  final GuideChapter chapter;

  /// Page to open first; null = where the reader stopped last time.
  final int? startPage;

  const GuideChapterScreen({super.key, required this.chapter, this.startPage});

  @override
  State<GuideChapterScreen> createState() => _GuideChapterScreenState();
}

class _GuideChapterScreenState extends State<GuideChapterScreen> {
  late final PageController _controller;
  late int _page;

  @override
  void initState() {
    super.initState();
    final provider = context.read<ExpenseProvider>();
    final last = widget.chapter.pages.length - 1;
    // A finished chapter opens on its first page; an unfinished one where
    // the reader stopped.
    final saved = provider.isGuideDone(widget.chapter.id)
        ? 0
        : provider.guidePage(widget.chapter.id);
    _page = (widget.startPage ?? saved).clamp(0, last);
    _controller = PageController(initialPage: _page);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  GuideChapter? get _nextChapter {
    final i = guideChapters.indexWhere((c) => c.id == widget.chapter.id);
    return (i >= 0 && i + 1 < guideChapters.length)
        ? guideChapters[i + 1]
        : null;
  }

  void _go(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final p = Provider.of<ExpenseProvider>(context);
    final b = p.isBurmese;
    final chapter = widget.chapter;
    final total = chapter.pages.length;
    final isLast = _page == total - 1;
    final next = _nextChapter;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          chapter.title.of(b),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_page + 1} / $total',
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          LinearProgressIndicator(value: (_page + 1) / total, minHeight: 3),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: total,
              onPageChanged: (i) {
                setState(() => _page = i);
                p.setGuidePage(chapter.id, i);
              },
              itemBuilder: (context, i) =>
                  _PageContent(page: chapter.pages[i], burmese: b, provider: p),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: _page == 0 ? null : () => _go(_page - 1),
                    icon: const Icon(CupertinoIcons.chevron_left, size: 16),
                    label: Text(p.t('Back')),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < total; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            width: i == _page ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: i == _page
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey.shade400,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!isLast)
                    FilledButton(
                      onPressed: () => _go(_page + 1),
                      child: Text(p.t('Continue')),
                    )
                  else ...[
                    if (next != null)
                      FilledButton.tonal(
                        onPressed: () {
                          p.markGuideDone(chapter.id);
                          Navigator.pushReplacement(
                            context,
                            CupertinoPageRoute(
                              builder: (_) => GuideChapterScreen(
                                chapter: next,
                                startPage: 0,
                              ),
                            ),
                          );
                        },
                        child: Text(p.t('Next Chapter')),
                      ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        p.markGuideDone(chapter.id);
                        Navigator.pop(context);
                      },
                      child: Text(p.t('Finish')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PageContent extends StatelessWidget {
  final GuidePage page;
  final bool burmese;
  final ExpenseProvider provider;
  const _PageContent({
    required this.page,
    required this.burmese,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                guideIcon(page.icon),
                size: 40,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            page.title.of(burmese),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            page.body.of(burmese),
            style: const TextStyle(fontSize: 16, height: 1.55),
          ),
          if (page.steps.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              provider.t('How to'),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < page.steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          page.steps[i].of(burmese),
                          style: const TextStyle(fontSize: 15, height: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (page.tip != null) ...[
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF3A3000)
                    : const Color(0xFFFFF7D6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    CupertinoIcons.lightbulb_fill,
                    size: 20,
                    color: Color(0xFFFF9500),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      page.tip!.of(burmese),
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (page.tryIt != null) ...[
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: () => TryNavigator.go(context, page.tryIt!),
                icon: const Icon(CupertinoIcons.play_circle_fill),
                label: Text(provider.t('Try it now')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
