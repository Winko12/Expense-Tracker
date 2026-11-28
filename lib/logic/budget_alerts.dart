/// Decides when a category limit alert should fire.
class BudgetAlerts {
  const BudgetAlerts._();

  static const int none = 0;
  static const int warning = 80; // 80% of the limit used
  static const int exceeded = 100; // limit reached

  /// Returns the alert level that was crossed by spending going from
  /// [before] to [after] (upward only). Each level fires once.
  static int crossed({
    required double before,
    required double after,
    required double limit,
  }) {
    if (limit <= 0 || after <= before) return none;
    final wasRatio = before / limit;
    final isRatio = after / limit;
    if (wasRatio < 1 && isRatio >= 1) return exceeded;
    if (wasRatio < 0.8 && isRatio >= 0.8) return warning;
    return none;
  }
}
