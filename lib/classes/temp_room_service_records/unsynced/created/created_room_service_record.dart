import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_record.dart';

part 'created_room_service_record.g.dart';

@HiveType(typeId: 204)
class CreatedRoomServiceRecord extends HiveObject {
  @HiveField(0)
  RoomServiceRecord record;

  CreatedRoomServiceRecord({required this.record});
}
