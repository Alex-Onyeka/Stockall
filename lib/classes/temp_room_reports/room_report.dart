import 'package:hive/hive.dart';

class RoomReport extends HiveObject {
  String uuid;
  int shopId;
  String roomUuid;
  String roomName;
  String title;
  String message;
  DateTime reportTime;
  String? bookingUuid;
  String? customerUuid;
  String? customerName;
  String? customerPhone;
  String? staffId;
  String? staffName;
  String? departmentUuid;
  String? departmentName;
  DateTime createdAt;
  DateTime? updatedAt;

  RoomReport({
    required this.uuid,
    required this.shopId,
    required this.roomUuid,
    required this.roomName,
    required this.title,
    required this.message,
    required this.reportTime,
    this.bookingUuid,
    this.customerUuid,
    this.customerName,
    this.customerPhone,
    this.staffId,
    this.staffName,
    this.departmentUuid,
    this.departmentName,
    required this.createdAt,
    this.updatedAt,
  });

  String get shortRef {
    final head = uuid.split('-').first;
    return (head.length > 6 ? head.substring(0, 6) : head).toUpperCase();
  }

  bool get hasBooking => bookingUuid != null && bookingUuid!.trim().isNotEmpty;

  RoomReport copyWith({
    String? uuid,
    int? shopId,
    String? roomUuid,
    String? roomName,
    String? title,
    String? message,
    DateTime? reportTime,
    String? bookingUuid,
    bool clearBooking = false,
    String? customerUuid,
    String? customerName,
    String? customerPhone,
    bool clearCustomer = false,
    String? staffId,
    String? staffName,
    String? departmentUuid,
    String? departmentName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RoomReport(
      uuid: uuid ?? this.uuid,
      shopId: shopId ?? this.shopId,
      roomUuid: roomUuid ?? this.roomUuid,
      roomName: roomName ?? this.roomName,
      title: title ?? this.title,
      message: message ?? this.message,
      reportTime: reportTime ?? this.reportTime,
      bookingUuid: clearBooking ? null : (bookingUuid ?? this.bookingUuid),
      customerUuid: clearCustomer ? null : (customerUuid ?? this.customerUuid),
      customerName: clearCustomer ? null : (customerName ?? this.customerName),
      customerPhone:
          clearCustomer ? null : (customerPhone ?? this.customerPhone),
      staffId: staffId ?? this.staffId,
      staffName: staffName ?? this.staffName,
      departmentUuid: departmentUuid ?? this.departmentUuid,
      departmentName: departmentName ?? this.departmentName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory RoomReport.fromJson(Map<String, dynamic> json) {
    return RoomReport(
      uuid: json['uuid'] as String,
      shopId: (json['shop_id'] as num).toInt(),
      roomUuid: json['room_uuid'] as String? ?? '',
      roomName: json['room_name'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      reportTime:
          json['report_time'] != null
              ? DateTime.parse(json['report_time']).toLocal()
              : (json['created_at'] != null
                  ? DateTime.parse(json['created_at']).toLocal()
                  : DateTime.now()),
      bookingUuid: json['booking_uuid'] as String?,
      customerUuid: json['customer_uuid'] as String?,
      customerName: json['customer_name'] as String?,
      customerPhone: json['customer_phone'] as String?,
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : DateTime.now(),
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at']).toLocal()
              : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'room_uuid': roomUuid,
      'room_name': roomName,
      'title': title,
      'message': message,
      'report_time': reportTime.toUtc().toIso8601String(),
      'booking_uuid': bookingUuid,
      'customer_uuid': customerUuid,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'staff_id': staffId,
      'staff_name': staffName,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': (updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
    };
  }
}

class CreatedRoomReport extends HiveObject {
  RoomReport report;
  CreatedRoomReport({required this.report});
}

class UpdatedRoomReport extends HiveObject {
  RoomReport report;
  UpdatedRoomReport({required this.report});
}

class DeletedRoomReport extends HiveObject {
  String reportUuid;
  int shopId;
  DeletedRoomReport({required this.reportUuid, required this.shopId});
}

// Manual Hive TypeAdapters (typeIds 216-219)

class RoomReportAdapter extends TypeAdapter<RoomReport> {
  @override
  final int typeId = 216;

  @override
  RoomReport read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return RoomReport(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      roomUuid: fields[2] as String,
      roomName: fields[3] as String,
      title: fields[4] as String,
      message: fields[5] as String,
      reportTime: fields[6] as DateTime,
      bookingUuid: fields[7] as String?,
      customerUuid: fields[8] as String?,
      customerName: fields[9] as String?,
      customerPhone: fields[10] as String?,
      staffId: fields[11] as String?,
      staffName: fields[12] as String?,
      departmentUuid: fields[13] as String?,
      departmentName: fields[14] as String?,
      createdAt: fields[15] as DateTime,
      updatedAt: fields[16] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, RoomReport obj) {
    writer
      ..writeByte(17)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.roomUuid)
      ..writeByte(3)
      ..write(obj.roomName)
      ..writeByte(4)
      ..write(obj.title)
      ..writeByte(5)
      ..write(obj.message)
      ..writeByte(6)
      ..write(obj.reportTime)
      ..writeByte(7)
      ..write(obj.bookingUuid)
      ..writeByte(8)
      ..write(obj.customerUuid)
      ..writeByte(9)
      ..write(obj.customerName)
      ..writeByte(10)
      ..write(obj.customerPhone)
      ..writeByte(11)
      ..write(obj.staffId)
      ..writeByte(12)
      ..write(obj.staffName)
      ..writeByte(13)
      ..write(obj.departmentUuid)
      ..writeByte(14)
      ..write(obj.departmentName)
      ..writeByte(15)
      ..write(obj.createdAt)
      ..writeByte(16)
      ..write(obj.updatedAt);
  }
}

class CreatedRoomReportAdapter extends TypeAdapter<CreatedRoomReport> {
  @override
  final int typeId = 217;

  @override
  CreatedRoomReport read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CreatedRoomReport(report: fields[0] as RoomReport);
  }

  @override
  void write(BinaryWriter writer, CreatedRoomReport obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.report);
  }
}

class UpdatedRoomReportAdapter extends TypeAdapter<UpdatedRoomReport> {
  @override
  final int typeId = 218;

  @override
  UpdatedRoomReport read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UpdatedRoomReport(report: fields[0] as RoomReport);
  }

  @override
  void write(BinaryWriter writer, UpdatedRoomReport obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.report);
  }
}

class DeletedRoomReportAdapter extends TypeAdapter<DeletedRoomReport> {
  @override
  final int typeId = 219;

  @override
  DeletedRoomReport read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DeletedRoomReport(
      reportUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeletedRoomReport obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.reportUuid)
      ..writeByte(1)
      ..write(obj.shopId);
  }
}
