import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';

part 'updated_room_attendant.g.dart';

@HiveType(typeId: 187)
class UpdatedRoomAttendant extends HiveObject {
  @HiveField(0)
  RoomAttendantClass attendant;

  UpdatedRoomAttendant({required this.attendant});
}
