import 'package:hive/hive.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';

part 'created_service_attendant.g.dart';

@HiveType(typeId: 208)
class CreatedServiceAttendant extends HiveObject {
  @HiveField(0)
  ServiceAttendant attendant;

  CreatedServiceAttendant({required this.attendant});
}
