// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'recurring_item.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RecurringItemAdapter extends TypeAdapter<RecurringItem> {
  @override
  final int typeId = 4;

  @override
  RecurringItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return RecurringItem(
      id: fields[0] as String,
      title: fields[1] as String,
      amount: fields[2] as double,
      isExpense: fields[3] as bool,
      category: fields[4] as String,
      paymentMethod: fields[5] as String,
      frequency: fields[6] as int,
      startDate: fields[7] as DateTime,
      lastGenerated: fields[8] as DateTime?,
      isActive: fields[9] == null ? true : fields[9] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, RecurringItem obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.amount)
      ..writeByte(3)
      ..write(obj.isExpense)
      ..writeByte(4)
      ..write(obj.category)
      ..writeByte(5)
      ..write(obj.paymentMethod)
      ..writeByte(6)
      ..write(obj.frequency)
      ..writeByte(7)
      ..write(obj.startDate)
      ..writeByte(8)
      ..write(obj.lastGenerated)
      ..writeByte(9)
      ..write(obj.isActive);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecurringItemAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
