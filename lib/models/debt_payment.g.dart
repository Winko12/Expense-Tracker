// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'debt_payment.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DebtPaymentAdapter extends TypeAdapter<DebtPayment> {
  @override
  final int typeId = 7;

  @override
  DebtPayment read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DebtPayment(
      id: fields[0] as String,
      debtId: fields[1] as String,
      amount: fields[2] as double,
      date: fields[3] as DateTime,
      paymentMethod: fields[4] as String,
    );
  }

  @override
  void write(BinaryWriter writer, DebtPayment obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.debtId)
      ..writeByte(2)
      ..write(obj.amount)
      ..writeByte(3)
      ..write(obj.date)
      ..writeByte(4)
      ..write(obj.paymentMethod);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DebtPaymentAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
