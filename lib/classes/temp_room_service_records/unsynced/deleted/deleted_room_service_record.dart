import 'package:hive/hive.dart';

part 'deleted_room_service_record.g.dart';

@HiveType(typeId: 206)
class DeletedRoomServiceRecord extends HiveObject {
  @HiveField(0)
  final String recordUuid;

  @HiveField(1)
  final int shopId;

  DeletedRoomServiceRecord({
    required this.recordUuid,
    required this.shopId,
  });
}
