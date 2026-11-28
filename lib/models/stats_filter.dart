/// Period selector of the statistics screen.
enum StatsFilter {
  thisMonth('This Month'),
  last30Days('Last 30 Days'),
  budgetCycle('Budget Cycle'),
  allTime('All Time'),
  customRange('Custom Range');

  const StatsFilter(this.label);

  /// English label. Also the key used for translation and for persistence
  /// (so values saved by older versions keep working).
  final String label;

  static StatsFilter fromLabel(String? label) {
    for (final f in StatsFilter.values) {
      if (f.label == label) return f;
    }
    return StatsFilter.thisMonth;
  }
}
