import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';

part 'updated_room.g.dart';

@HiveType(typeId: 174)
class UpdatedRoom extends HiveObject {
  @HiveField(0)
  RoomClass room;

  UpdatedRoom({required this.room});
}
