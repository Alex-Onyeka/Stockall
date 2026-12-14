import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_record.dart';

part 'updated_service_record.g.dart';

@HiveType(typeId: 197)
class UpdatedServiceRecord extends HiveObject {
  @HiveField(0)
  ServiceRecord record;

  UpdatedServiceRecord({required this.record});
}
