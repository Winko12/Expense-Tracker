part of 'expense_provider.dart';

// Savings goals and the monthly savings that is set aside.
// Part of ExpenseProvider (same library). The fields stay in the class
// because an extension can not hold state.
extension ExpenseProviderSavings on ExpenseProvider {
  List<GoalItem> get goals => _goals;

  void loadGoals() {
    _goals = _goalBox.values.toList();
    _notify();
  }

  Future<void> addGoal(GoalItem goal) async {
    goal.name = goal.name.trim();
    goal.targetAmount = roundMoney(goal.targetAmount);
    if (goal.name.isEmpty || goal.targetAmount <= 0) return;
    await _goalBox.add(goal);
    loadGoals();
  }

  Future<void> updateGoal(
    GoalItem goal, {
    required String name,
    required double target,
    required DateTime? deadline,
  }) async {
    final n = name.trim();
    if (n.isEmpty || target <= 0) return;
    goal.name = n;
    goal.targetAmount = roundMoney(target);
    goal.deadline = deadline;
    await goal.save();
    loadGoals();
  }

  /// Adds (positive) or withdraws (negative) saved money.
  Future<void> changeGoalSaved(GoalItem goal, double change) async {
    goal.savedAmount = GoalMath.applyChange(goal.savedAmount, change);
    await goal.save();
    loadGoals();
  }

  Future<void> deleteGoal(GoalItem goal) async {
    await goal.delete();
    loadGoals();
  }
}
