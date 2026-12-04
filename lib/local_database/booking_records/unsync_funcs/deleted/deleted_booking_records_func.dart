import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_booking_records/unsynced/deleted/deleted_booking_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class DeletedBookingRecordsFunc {
  static final DeletedBookingRecordsFunc instance = DeletedBookingRecordsFunc._internal();
  factory DeletedBookingRecordsFunc() => instance;
  DeletedBookingRecordsFunc._internal();

  Box<DeletedBookingRecord>? _box;
  final String boxName = 'deletedBookingRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(DeletedBookingRecordAdapter());
    _box = await openBoxSafely<DeletedBookingRecord>(boxName);
  }

  Box<DeletedBookingRecord> get box {
    if (_box == null) {
      throw Exception(
        'DeletedBookingRecordsFunc not initialized. Call await DeletedBookingRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<DeletedBookingRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(DeletedBookingRecord item) async {
    try {
      await box.put(item.bookingUuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedBookingRecordsFunc put failed ❌: $e');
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
      await mainLocalLog('DeletedBookingRecordsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedBookingRecordsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
