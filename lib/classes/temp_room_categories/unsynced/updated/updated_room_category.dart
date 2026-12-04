import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_categories/room_category_class.dart';

part 'updated_room_category.g.dart';

@HiveType(typeId: 178)
class UpdatedRoomCategory extends HiveObject {
  @HiveField(0)
  RoomCategoryClass category;

  UpdatedRoomCategory({required this.category});
}
