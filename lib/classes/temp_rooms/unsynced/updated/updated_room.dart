import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';

part 'updated_room.g.dart';

@HiveType(typeId: 174)
class UpdatedRoom extends HiveObject {
  @HiveField(0)
  RoomClass room;

  // Only the room's housekeeping changed: just those columns are
  // uploaded. Queued beside a full update of the same room, not over it.
  @HiveField(1)
  bool? housekeepingOnly;

  UpdatedRoom({required this.room, this.housekeepingOnly});

  bool get isHousekeepingOnly => housekeepingOnly == true;
}
