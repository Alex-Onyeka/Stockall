import 'package:hive/hive.dart';

part 'deleted_room.g.dart';

@HiveType(typeId: 175)
class DeletedRoom extends HiveObject {
  @HiveField(0)
  final String roomUuid;

  @HiveField(1)
  final int shopId;

  DeletedRoom({
    required this.roomUuid,
    required this.shopId,
  });
}
