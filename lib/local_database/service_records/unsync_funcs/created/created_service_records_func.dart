import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/unsynced/created_service_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class CreatedServiceRecordsFunc {
  static final CreatedServiceRecordsFunc instance =
      CreatedServiceRecordsFunc._internal();
  factory CreatedServiceRecordsFunc() => instance;
  CreatedServiceRecordsFunc._internal();

  Box<CreatedServiceRecord>? _box;
  final String boxName = 'createdServiceRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(ServiceRecordAdapter());
    safeRegisterAdapter(CreatedServiceRecordAdapter());
    _box = await openBoxSafely<CreatedServiceRecord>(boxName);
  }

  Box<CreatedServiceRecord> get box {
    if (_box == null) {
      throw Exception('CreatedServiceRecordsFunc not initialized.');
    }
    return _box!;
  }

  List<CreatedServiceRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  CreatedServiceRecord? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  Future<void> put(CreatedServiceRecord item) async {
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
