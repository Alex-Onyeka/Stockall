import 'package:hive/hive.dart';

part 'deleted_service_category.g.dart';

@HiveType(typeId: 202)
class DeletedServiceCategory extends HiveObject {
  @HiveField(0)
  String categoryUuid;

  @HiveField(1)
  int shopId;

  DeletedServiceCategory({
    required this.categoryUuid,
    required this.shopId,
  });
}
