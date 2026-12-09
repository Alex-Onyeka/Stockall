import 'package:hive/hive.dart';

part 'deleted_room_attendant.g.dart';

@HiveType(typeId: 188)
class DeletedRoomAttendant extends HiveObject {
  @HiveField(0)
  final String attendantUuid;

  @HiveField(1)
  final int shopId;

  DeletedRoomAttendant({
    required this.attendantUuid,
    required this.shopId,
  });
}
