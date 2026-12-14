// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'temp_main_cart.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TempMainCartAdapter extends TypeAdapter<TempMainCart> {
  @override
  final int typeId = 70;

  @override
  TempMainCart read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TempMainCart(
      cartQueue: (fields[0] as List).cast<TempCart>(),
      mainCartId: fields[2] as String?,
      subStaff: fields[1] as TempSubStaff?,
      bookingUuid: fields[3] as String?,
      bookingCartKind: fields[4] as int?,
      serviceRecordUuid: fields[5] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, TempMainCart obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.cartQueue)
      ..writeByte(1)
      ..write(obj.subStaff)
      ..writeByte(2)
      ..write(obj.mainCartId)
      ..writeByte(3)
      ..write(obj.bookingUuid)
      ..writeByte(4)
      ..write(obj.bookingCartKind)
      ..writeByte(5)
      ..write(obj.serviceRecordUuid);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TempMainCartAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
