import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_categories/room_category_class.dart';

part 'created_room_category.g.dart';

@HiveType(typeId: 177)
class CreatedRoomCategory extends HiveObject {
  @HiveField(0)
  RoomCategoryClass category;

  CreatedRoomCategory({required this.category});
}
