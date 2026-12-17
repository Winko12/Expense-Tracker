import 'goal_math.dart';
import 'money.dart';

/// What the savings plan needs to know about one goal.
class SavingsGoalInfo {
  final String id;
  final double saved;
  final double target;
  final DateTime? deadline;

  const SavingsGoalInfo({
    required this.id,
    required this.saved,
    required this.target,
    this.deadline,
  });
}

/// Suggests how a month's savings could be split between goals.
/// It is only a suggestion: the person can type any amount per goal.
class SavingsPlan {
  const SavingsPlan._();

  /// Rules:
  /// 1. Goals with a deadline come first (earliest deadline first). Each gets
  ///   what it needs per month to finish on time, as far as the money lasts.
  /// 2. What is left is shared equally between goals without a deadline.
  /// 3. No goal gets more than it still needs, and nothing negative.
  /// Money that no goal needs stays unallocated (it is simply not in the map).
  static Map<String, double> suggest({
    required double budget,
    required List<SavingsGoalInfo> goals,
    required DateTime now,
  }) {
    final result = <String, double>{};
    var left = roundMoney(budget);
    if (left <= 0) return result;

    final open = goals
        .where((g) => GoalMath.remaining(g.saved, g.target) > 0)
        .toList();

    final withDeadline = open.where((g) => g.deadline != null).toList()
      ..sort((a, b) => a.deadline!.compareTo(b.deadline!));
    for (final g in withDeadline) {
      if (left <= 0) break;
      final need = GoalMath.monthlyNeeded(
        saved: g.saved,
        target: g.target,
        deadline: g.deadline,
        now: now,
      );
      if (need == null || need <= 0) continue;
      final give = roundMoney(need < left ? need : left);
      result[g.id] = give;
      left = roundMoney(left - give);
    }

    final noDeadline = open.where((g) => g.deadline == null).toList();
    if (noDeadline.isNotEmpty && left > 0) {
      // Share equally; a goal that needs less than its share is capped and
      // the rest is shared again between the others.
      var pending = List<SavingsGoalInfo>.from(noDeadline);
      while (pending.isNotEmpty && left > 0) {
        // round DOWN to cents so the shares never add up to more than `left`
        final share = (left / pending.length * 100).floorToDouble() / 100;
        if (share <= 0) break;
        final next = <SavingsGoalInfo>[];
        var spent = 0.0;
        for (final g in pending) {
          final room = roundMoney(
            GoalMath.remaining(g.saved, g.target) - (result[g.id] ?? 0),
          );
          if (room <= share) {
            result[g.id] = roundMoney((result[g.id] ?? 0) + room);
            spent += room;
          } else {
            next.add(g);
          }
        }
        if (next.length == pending.length) {
          // nobody is capped: give everybody their share and stop
          for (final g in pending) {
            result[g.id] = roundMoney((result[g.id] ?? 0) + share);
            spent += share;
          }
          left = roundMoney(left - spent);
          break;
        }
        left = roundMoney(left - spent);
        pending = next;
      }
    }

    result.removeWhere((_, v) => v <= 0);
    return result;
  }
}
