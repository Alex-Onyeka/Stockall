import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';

part 'created_room_attendant.g.dart';

@HiveType(typeId: 186)
class CreatedRoomAttendant extends HiveObject {
  @HiveField(0)
  RoomAttendantClass attendant;

  CreatedRoomAttendant({required this.attendant});
}
