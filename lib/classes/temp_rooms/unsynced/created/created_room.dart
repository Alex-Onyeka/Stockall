import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';

part 'created_room.g.dart';

@HiveType(typeId: 173)
class CreatedRoom extends HiveObject {
  @HiveField(0)
  RoomClass room;

  CreatedRoom({required this.room});
}
