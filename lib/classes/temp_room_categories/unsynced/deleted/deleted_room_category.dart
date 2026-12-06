import 'package:hive/hive.dart';

part 'deleted_room_category.g.dart';

@HiveType(typeId: 179)
class DeletedRoomCategory extends HiveObject {
  @HiveField(0)
  final String categoryUuid;

  @HiveField(1)
  final int shopId;

  DeletedRoomCategory({
    required this.categoryUuid,
    required this.shopId,
  });
}
