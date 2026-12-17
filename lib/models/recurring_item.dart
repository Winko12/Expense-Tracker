import 'package:hive/hive.dart';

import '../data/stored_object.dart';

part 'recurring_item.g.dart';

/// A transaction that repeats (salary, rent, subscriptions...).
/// Due occurrences are turned into normal transactions by the provider.
@HiveType(typeId: 4) // Transaction=0, Category=1, Debt=2, Wallet=3
class RecurringItem extends StoredObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String title;

  @HiveField(2)
  double amount;

  @HiveField(3)
  bool isExpense;

  @HiveField(4)
  String category;

  @HiveField(5)
  String paymentMethod;

  /// Unit of the schedule: 0 = week, 1 = month, 2 = day, 3 = year.
  @HiveField(6)
  int frequency;

  /// "Every N units" (1 = every week / month / ...). Not in the old Hive
  /// data: it only exists in SQLite (schema version 2), the default is 1.
  int intervalCount;

  @HiveField(7)
  DateTime startDate;

  /// Date of the most recent occurrence that was already generated.
  @HiveField(8)
  DateTime? lastGenerated;

  @HiveField(9, defaultValue: true)
  bool isActive;

  RecurringItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.isExpense,
    required this.category,
    required this.paymentMethod,
    required this.frequency,
    this.intervalCount = 1,
    required this.startDate,
    this.lastGenerated,
    this.isActive = true,
  });

  RecurringItem copy() => RecurringItem(
    id: id,
    title: title,
    amount: amount,
    isExpense: isExpense,
    category: category,
    paymentMethod: paymentMethod,
    frequency: frequency,
    intervalCount: intervalCount,
    startDate: startDate,
    lastGenerated: lastGenerated,
    isActive: isActive,
  );
}
