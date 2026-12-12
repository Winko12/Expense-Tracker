import 'package:hive/hive.dart';

import '../data/stored_object.dart';

part 'goal_item.g.dart';

/// A savings goal (e.g. "New phone"). Progress is tracked by hand with
/// "add money" / "withdraw"; it does not touch the ledger.
@HiveType(typeId: 5) // Transaction=0, Category=1, Debt=2, Wallet=3, Recurring=4
class GoalItem extends StoredObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  double targetAmount;

  @HiveField(3)
  double savedAmount;

  @HiveField(4)
  DateTime? deadline;

  GoalItem({
    required this.id,
    required this.name,
    required this.targetAmount,
    this.savedAmount = 0,
    this.deadline,
  });

  GoalItem copy() => GoalItem(
    id: id,
    name: name,
    targetAmount: targetAmount,
    savedAmount: savedAmount,
    deadline: deadline,
  );
}
