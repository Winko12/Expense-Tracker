import '../models/transaction.dart';
import 'budget_math.dart';

enum TxType { all, expense, income, transfer }

/// Advanced filter for the transaction list (search text is separate).
/// When [from] / [to] is set it replaces the month selector.
class TxFilter {
  final TxType type;
  final Set<String> categories;
  final Set<String> wallets;
  final double? minAmount;
  final double? maxAmount;
  final DateTime? from;
  final DateTime? to;

  const TxFilter({
    this.type = TxType.all,
    this.categories = const {},
    this.wallets = const {},
    this.minAmount,
    this.maxAmount,
    this.from,
    this.to,
  });

  static const TxFilter none = TxFilter();

  bool get hasDateRange => from != null || to != null;

  bool get isActive =>
      type != TxType.all ||
      categories.isNotEmpty ||
      wallets.isNotEmpty ||
      minAmount != null ||
      maxAmount != null ||
      hasDateRange;

  /// How many separate conditions are on (for the badge).
  int get activeCount =>
      (type != TxType.all ? 1 : 0) +
      (categories.isNotEmpty ? 1 : 0) +
      (wallets.isNotEmpty ? 1 : 0) +
      (minAmount != null || maxAmount != null ? 1 : 0) +
      (hasDateRange ? 1 : 0);

  bool matchesDate(DateTime d) {
    if (!hasDateRange) return true;
    final day = BudgetMath.dayKey(d);
    if (from != null && day < BudgetMath.dayKey(from!)) return false;
    if (to != null && day > BudgetMath.dayKey(to!)) return false;
    return true;
  }

  bool matches(Transaction tx) {
    if (!isActive) return true; // fast path: nothing to check
    switch (type) {
      case TxType.all:
        break;
      case TxType.expense:
        if (!tx.isExpense || tx.isTransfer) return false;
      case TxType.income:
        if (tx.isExpense || tx.isTransfer) return false;
      case TxType.transfer:
        if (!tx.isTransfer) return false;
    }
    if (categories.isNotEmpty && !categories.contains(tx.category)) {
      return false;
    }
    if (wallets.isNotEmpty && !wallets.contains(tx.paymentMethod)) {
      return false;
    }
    if (minAmount != null && tx.amount < minAmount!) return false;
    if (maxAmount != null && tx.amount > maxAmount!) return false;
    return matchesDate(tx.date);
  }

  TxFilter copyWith({
    TxType? type,
    Set<String>? categories,
    Set<String>? wallets,
    double? minAmount,
    double? maxAmount,
    DateTime? from,
    DateTime? to,
    bool clearAmount = false,
    bool clearDates = false,
  }) => TxFilter(
    type: type ?? this.type,
    categories: categories ?? this.categories,
    wallets: wallets ?? this.wallets,
    minAmount: clearAmount ? null : (minAmount ?? this.minAmount),
    maxAmount: clearAmount ? null : (maxAmount ?? this.maxAmount),
    from: clearDates ? null : (from ?? this.from),
    to: clearDates ? null : (to ?? this.to),
  );
}
