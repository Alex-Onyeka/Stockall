import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_booking_records/unsynced/updated/updated_booking_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class UpdatedBookingRecordsFunc {
  static final UpdatedBookingRecordsFunc instance = UpdatedBookingRecordsFunc._internal();
  factory UpdatedBookingRecordsFunc() => instance;
  UpdatedBookingRecordsFunc._internal();

  Box<UpdatedBookingRecord>? _box;
  final String boxName = 'updatedBookingRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(UpdatedBookingRecordAdapter());
    _box = await openBoxSafely<UpdatedBookingRecord>(boxName);
  }

  Box<UpdatedBookingRecord> get box {
    if (_box == null) {
      throw Exception(
        'UpdatedBookingRecordsFunc not initialized. Call await UpdatedBookingRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<UpdatedBookingRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(UpdatedBookingRecord item) async {
    try {
      await box.put(item.booking.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedBookingRecordsFunc put failed ❌: $e');
      return 0;
    }
  }

  bool contains(String uuid) {
    if (_box == null || !_box!.isOpen) return false;
    return box.containsKey(uuid);
  }

  Future<int> delete(String uuid) async {
    try {
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedBookingRecordsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedBookingRecordsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
