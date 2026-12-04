// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_document_template.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedDocumentTemplateAdapter
    extends TypeAdapter<UpdatedDocumentTemplate> {
  @override
  final int typeId = 186;

  @override
  UpdatedDocumentTemplate read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return UpdatedDocumentTemplate(
      template: fields[0] as DocumentTemplate,
    );
  }

  @override
  void write(
    BinaryWriter writer,
    UpdatedDocumentTemplate obj,
  ) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.template);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpdatedDocumentTemplateAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
