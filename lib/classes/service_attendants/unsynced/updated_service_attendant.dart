import 'package:hive/hive.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';

part 'updated_service_attendant.g.dart';

@HiveType(typeId: 209)
class UpdatedServiceAttendant extends HiveObject {
  @HiveField(0)
  ServiceAttendant attendant;

  UpdatedServiceAttendant({required this.attendant});
}
