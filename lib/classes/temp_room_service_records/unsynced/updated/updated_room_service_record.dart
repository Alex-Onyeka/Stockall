import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_record.dart';

part 'updated_room_service_record.g.dart';

@HiveType(typeId: 205)
class UpdatedRoomServiceRecord extends HiveObject {
  @HiveField(0)
  RoomServiceRecord record;

  UpdatedRoomServiceRecord({required this.record});
}
