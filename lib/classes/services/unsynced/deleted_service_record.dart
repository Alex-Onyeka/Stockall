import 'package:hive/hive.dart';

part 'deleted_service_record.g.dart';

@HiveType(typeId: 198)
class DeletedServiceRecord extends HiveObject {
  @HiveField(0)
  String recordUuid;

  @HiveField(1)
  int shopId;

  DeletedServiceRecord({
    required this.recordUuid,
    required this.shopId,
  });
}
