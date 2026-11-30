import 'money.dart';

class SplitShare {
  final String name;
  final double amount;
  const SplitShare(this.name, this.amount);
}

/// Splitting a bill between friends. Works in cents so the shares always add
/// up to the total exactly.
class SplitMath {
  const SplitMath._();

  /// [count] equal shares of [total]; the leftover cents go to the first
  /// people (10.00 / 3 -> 3.34, 3.33, 3.33).
  static List<double> equalShares(double total, int count) {
    if (count <= 0) return const [];
    final cents = (roundMoney(total) * 100).round();
    final base = cents ~/ count;
    final extra = cents % count;
    return [for (var i = 0; i < count; i++) (base + (i < extra ? 1 : 0)) / 100];
  }

  /// What is left for me after the friends' [shares].
  static double myShare(double total, Iterable<double> shares) =>
      roundMoney(roundMoney(total) - sumMoney(shares));
}
