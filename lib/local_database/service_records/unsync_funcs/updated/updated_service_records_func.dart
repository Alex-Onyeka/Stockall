import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/unsynced/updated_service_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class UpdatedServiceRecordsFunc {
  static final UpdatedServiceRecordsFunc instance =
      UpdatedServiceRecordsFunc._internal();
  factory UpdatedServiceRecordsFunc() => instance;
  UpdatedServiceRecordsFunc._internal();

  Box<UpdatedServiceRecord>? _box;
  final String boxName = 'updatedServiceRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(ServiceRecordAdapter());
    safeRegisterAdapter(UpdatedServiceRecordAdapter());
    _box = await openBoxSafely<UpdatedServiceRecord>(boxName);
  }

  Box<UpdatedServiceRecord> get box {
    if (_box == null) {
      throw Exception('UpdatedServiceRecordsFunc not initialized.');
    }
    return _box!;
  }

  List<UpdatedServiceRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  UpdatedServiceRecord? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  Future<void> put(UpdatedServiceRecord item) async {
    if (_box == null || !_box!.isOpen) return;
    await box.put(item.record.uuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box == null || !_box!.isOpen) return;
    await box.delete(uuid);
  }

  Future<void> clear() async {
    if (_box == null || !_box!.isOpen) return;
    await box.clear();
  }
}
