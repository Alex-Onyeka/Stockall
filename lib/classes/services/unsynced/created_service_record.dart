import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_record.dart';

part 'created_service_record.g.dart';

@HiveType(typeId: 196)
class CreatedServiceRecord extends HiveObject {
  @HiveField(0)
  ServiceRecord record;

  CreatedServiceRecord({required this.record});
}
