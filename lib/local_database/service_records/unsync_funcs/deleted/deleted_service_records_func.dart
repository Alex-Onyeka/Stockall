import 'package:hive/hive.dart';
import 'package:stockall/classes/services/unsynced/deleted_service_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class DeletedServiceRecordsFunc {
  static final DeletedServiceRecordsFunc instance =
      DeletedServiceRecordsFunc._internal();
  factory DeletedServiceRecordsFunc() => instance;
  DeletedServiceRecordsFunc._internal();

  Box<DeletedServiceRecord>? _box;
  final String boxName = 'deletedServiceRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(DeletedServiceRecordAdapter());
    _box = await openBoxSafely<DeletedServiceRecord>(boxName);
  }

  Box<DeletedServiceRecord> get box {
    if (_box == null) {
      throw Exception('DeletedServiceRecordsFunc not initialized.');
    }
    return _box!;
  }

  List<DeletedServiceRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  Future<void> put(DeletedServiceRecord item) async {
    if (_box == null || !_box!.isOpen) return;
    await box.put(item.recordUuid, item);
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
