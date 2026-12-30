part of 'expense_provider.dart';

// Which user-guide pages and chapters have been read.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderGuide on ExpenseProvider {
  Map<String, int> get _guidePages => _memo<Map<String, int>>('guidePages', () {
    final raw = _settings.get('guidePages');
    if (raw is! Map) return <String, int>{};
    return {
      for (final e in raw.entries)
        if (e.value is int) e.key.toString(): e.value as int,
    };
  });

  Set<String> get _guideDone => _memo<Set<String>>('guideDone', () {
    final raw = _settings.get('guideDone');
    if (raw is! List) return <String>{};
    return {for (final e in raw) e.toString()};
  });

  int guidePage(String chapterId) => _guidePages[chapterId] ?? 0;

  bool isGuideDone(String chapterId) => _guideDone.contains(chapterId);

  int get guideDoneCount => _guideDone.length;

  void setGuidePage(String chapterId, int page) {
    final map = Map<String, int>.of(_guidePages)..[chapterId] = page;
    _settings.put('guidePages', map);
    _notify();
  }

  void markGuideDone(String chapterId) {
    final set = Set<String>.of(_guideDone)..add(chapterId);
    _settings.put('guideDone', set.toList());
    _notify();
  }

  void resetGuideProgress() {
    _settings.delete('guidePages');
    _settings.delete('guideDone');
    _notify();
  }
}
