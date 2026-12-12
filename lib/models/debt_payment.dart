import 'package:hive/hive.dart';

import '../data/stored_object.dart';

part 'debt_payment.g.dart';

/// One (possibly partial) repayment of a debt. Each payment has its own
/// ledger transaction with the id `dpay_<id>`.
@HiveType(typeId: 7) // Transaction=0 ... Goal=5, Template=6
class DebtPayment extends StoredObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String debtId;

  @HiveField(2)
  double amount;

  @HiveField(3)
  DateTime date;

  @HiveField(4)
  String paymentMethod;

  DebtPayment({
    required this.id,
    required this.debtId,
    required this.amount,
    required this.date,
    required this.paymentMethod,
  });

  DebtPayment copy() => DebtPayment(
    id: id,
    debtId: debtId,
    amount: amount,
    date: date,
    paymentMethod: paymentMethod,
  );
}
