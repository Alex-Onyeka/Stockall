import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_record.dart';

part 'updated_service_record.g.dart';

@HiveType(typeId: 197)
class UpdatedServiceRecord extends HiveObject {
  @HiveField(0)
  ServiceRecord record;

  // The columns changed on this device since the last upload: only these
  // are sent, so an old copy never undoes another device's change. Null
  // (queued by an older version) sends every column.
  @HiveField(1)
  List<String>? changedColumns;

  UpdatedServiceRecord({required this.record, this.changedColumns});
}
