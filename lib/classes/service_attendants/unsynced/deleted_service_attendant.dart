import 'package:hive/hive.dart';

part 'deleted_service_attendant.g.dart';

@HiveType(typeId: 210)
class DeletedServiceAttendant extends HiveObject {
  @HiveField(0)
  final String attendantUuid;

  @HiveField(1)
  final int shopId;

  DeletedServiceAttendant({required this.attendantUuid, required this.shopId});
}
