import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_category_class.dart';

part 'updated_service_category.g.dart';

@HiveType(typeId: 201)
class UpdatedServiceCategory extends HiveObject {
  @HiveField(0)
  ServiceCategoryClass category;

  UpdatedServiceCategory({required this.category});
}
