import 'package:hive/hive.dart';

import '../data/stored_object.dart';

part 'template_item.g.dart';

/// A saved quick entry ("Coffee 1500 Food Cash"). Amount 0 = ask each time.
@HiveType(typeId: 6) // Transaction=0 ... Recurring=4, Goal=5
class TemplateItem extends StoredObject {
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

  /// How many times it was used (most used come first).
  @HiveField(6, defaultValue: 0)
  int uses;

  TemplateItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.isExpense,
    required this.category,
    required this.paymentMethod,
    this.uses = 0,
  });

  TemplateItem copy() => TemplateItem(
    id: id,
    title: title,
    amount: amount,
    isExpense: isExpense,
    category: category,
    paymentMethod: paymentMethod,
    uses: uses,
  );
}
