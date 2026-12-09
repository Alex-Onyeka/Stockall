import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/created/created_booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/deleted/deleted_booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/updated/updated_booking_records_func.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class BookingRecordsFunc {
  static final BookingRecordsFunc instance = BookingRecordsFunc._internal();
  factory BookingRecordsFunc() => instance;
  BookingRecordsFunc._internal();

  Box<BookingRecord>? _box;
  final String boxName = 'bookingRecordsBoxStockall';

  // Opens the main box, then its sync queue boxes.
  Future<void> init() async {
    safeRegisterAdapter(BookingRecordAdapter());
    safeRegisterAdapter(BookingRoomServiceAdapter());
    _box = await openBoxSafely<BookingRecord>(boxName);
    try {
      await CreatedBookingRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing CreatedBookingRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await UpdatedBookingRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing UpdatedBookingRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await DeletedBookingRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing DeletedBookingRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    await mainLocalLog('Booking Records Box Initialized');
  }

  Box<BookingRecord> get box {
    if (_box == null) {
      throw Exception(
        'BookingRecordsFunc not initialized. Call await BookingRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<BookingRecord> getAll() {
    try {
      if (_box == null || !_box!.isOpen) return [];
      final items = box.values.toList();
      items.sort((a, b) => b.start.compareTo(a.start));
      return items;
    } catch (e, s) {
      mainLocalLog(
        'Error reading Booking Records: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  BookingRecord? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  // Replaces the whole box with a fresh list from Supabase.
  Future<int> insertAll(List<BookingRecord> items) async {
    try {
      await box.clear();
      await box.putAll({for (final item in items) item.uuid: item});
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Booking Records insert failed ❌: $e');
      return 0;
    }
  }

  // Replaces only active bookings for [shopId] with a fresh list from Supabase,
  // preserving any cached past/cancelled/checked-out bookings.
  Future<int> replaceActiveBookings(
    int shopId,
    List<BookingRecord> items,
  ) async {
    try {
      final staleKeys = [
        for (final entry in box.toMap().entries)
          if (entry.value.shopId == shopId && entry.value.holdsRoom)
            entry.key,
      ];
      if (staleKeys.isNotEmpty) {
        await box.deleteAll(staleKeys);
      }
      await box.putAll({for (final item in items) item.uuid: item});
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Active Booking Records insert failed ❌: $e');
      return 0;
    }
  }

  Future<int> put(BookingRecord item) async {
    try {
      await box.put(item.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Booking Records put failed ❌: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Booking Records delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Booking Records clear failed ❌: $e');
      return 0;
    }
  }

  bool hasPendingChanges() {
    return CreatedBookingRecordsFunc().getAll().isNotEmpty ||
        UpdatedBookingRecordsFunc().getAll().isNotEmpty ||
        DeletedBookingRecordsFunc().getAll().isNotEmpty;
  }

  // Nothing waiting to sync and no sync running.
  bool isSynced() {
    return !hasPendingChanges() && returnData().isSyncing == false;
  }
}
