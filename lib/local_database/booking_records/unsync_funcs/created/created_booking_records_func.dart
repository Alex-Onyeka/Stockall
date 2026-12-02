import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_booking_records/unsynced/created/created_booking_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class CreatedBookingRecordsFunc {
  static final CreatedBookingRecordsFunc instance = CreatedBookingRecordsFunc._internal();
  factory CreatedBookingRecordsFunc() => instance;
  CreatedBookingRecordsFunc._internal();

  Box<CreatedBookingRecord>? _box;
  final String boxName = 'createdBookingRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(CreatedBookingRecordAdapter());
    _box = await openBoxSafely<CreatedBookingRecord>(boxName);
  }

  Box<CreatedBookingRecord> get box {
    if (_box == null) {
      throw Exception(
        'CreatedBookingRecordsFunc not initialized. Call await CreatedBookingRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<CreatedBookingRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(CreatedBookingRecord item) async {
    try {
      await box.put(item.booking.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedBookingRecordsFunc put failed ❌: $e');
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
      await mainLocalLog('CreatedBookingRecordsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedBookingRecordsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
