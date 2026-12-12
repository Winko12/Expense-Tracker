import 'package:hive/hive.dart';

import '../data/stored_object.dart';

// This tells Flutter that a generated file will be created soon
part 'transaction.g.dart';

@HiveType(typeId: 0)
class Transaction extends StoredObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String title;

  @HiveField(2)
  double amount;

  @HiveField(3)
  DateTime date;

  @HiveField(4)
  bool isExpense;

  @HiveField(5)
  String category;

  @HiveField(6)
  String paymentMethod;

  /// True for the two linked rows created by a wallet-to-wallet transfer.
  /// Transfers move money between wallets, so they are excluded from
  /// income/expense totals and statistics.
  @HiveField(7, defaultValue: false)
  bool isTransfer;

  /// Free text note (optional).
  @HiveField(8, defaultValue: '')
  String note;

  /// Path of a receipt photo stored in the app folder (optional).
  /// Photos are not part of JSON backups.
  @HiveField(9)
  String? receiptPath;

  Transaction({
    required this.id,
    required this.title,
    required this.amount,
    required this.date,
    required this.isExpense,
    required this.category,
    required this.paymentMethod,
    this.isTransfer = false,
    this.note = '',
    this.receiptPath,
  });

  /// Detached copy (not stored in the database). Used for undo and migration.
  Transaction copy() => Transaction(
    id: id,
    title: title,
    amount: amount,
    date: date,
    isExpense: isExpense,
    category: category,
    paymentMethod: paymentMethod,
    isTransfer: isTransfer,
    note: note,
    receiptPath: receiptPath,
  );
}
