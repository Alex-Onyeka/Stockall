import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_category_class.dart';

part 'created_service_category.g.dart';

@HiveType(typeId: 200)
class CreatedServiceCategory extends HiveObject {
  @HiveField(0)
  ServiceCategoryClass category;

  CreatedServiceCategory({required this.category});
}
