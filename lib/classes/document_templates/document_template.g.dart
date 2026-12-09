// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'document_template.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DocumentTemplateAdapter
    extends TypeAdapter<DocumentTemplate> {
  @override
  final int typeId = 189;

  @override
  DocumentTemplate read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return DocumentTemplate(
      shopId: fields[0] as int,
      documentType: fields[1] as String,
      format: fields[2] as String,
      layout: fields[3] as String,
      showLogo: fields[4] as bool,
      showName: fields[5] as bool,
      logoSize: fields[6] as String,
      showAddress: fields[7] as bool,
      showPhone: fields[8] as bool,
      showEmail: fields[9] as bool,
      showFacebook: fields[10] as bool,
      showInstagram: fields[11] as bool,
      closingRemark: fields[12] as String?,
      createdAt: fields[13] as DateTime?,
      updatedAt: fields[14] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, DocumentTemplate obj) {
    writer
      ..writeByte(15)
      ..writeByte(0)
      ..write(obj.shopId)
      ..writeByte(1)
      ..write(obj.documentType)
      ..writeByte(2)
      ..write(obj.format)
      ..writeByte(3)
      ..write(obj.layout)
      ..writeByte(4)
      ..write(obj.showLogo)
      ..writeByte(5)
      ..write(obj.showName)
      ..writeByte(6)
      ..write(obj.logoSize)
      ..writeByte(7)
      ..write(obj.showAddress)
      ..writeByte(8)
      ..write(obj.showPhone)
      ..writeByte(9)
      ..write(obj.showEmail)
      ..writeByte(10)
      ..write(obj.showFacebook)
      ..writeByte(11)
      ..write(obj.showInstagram)
      ..writeByte(12)
      ..write(obj.closingRemark)
      ..writeByte(13)
      ..write(obj.createdAt)
      ..writeByte(14)
      ..write(obj.updatedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentTemplateAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
