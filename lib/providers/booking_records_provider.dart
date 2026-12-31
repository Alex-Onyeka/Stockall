import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_customer_account_receipts/customer_account_receipts.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/classes/temp_booking_records/unsynced/created/created_booking_record.dart';
import 'package:stockall/classes/temp_booking_records/unsynced/deleted/deleted_booking_record.dart';
import 'package:stockall/classes/temp_booking_records/unsynced/updated/updated_booking_record.dart';
import 'package:stockall/local_database/booking_records/booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/created/created_booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/deleted/deleted_booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/updated/updated_booking_records_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/created/created_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/deleted/deleted_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/updated/updated_receipts_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Result of a booking action: ok, a message to show, or the clashes
// that stopped it.
class BookingResult {
  final bool isOk;
  final String? error;
  final BookingConflicts? conflicts;
  final BookingRecord? booking;
  final TempMainReceipt? receipt;

  const BookingResult._({
    required this.isOk,
    this.error,
    this.conflicts,
    this.booking,
    this.receipt,
  });

  factory BookingResult.ok({
    BookingRecord? booking,
    TempMainReceipt? receipt,
  }) => BookingResult._(isOk: true, booking: booking, receipt: receipt);

  factory BookingResult.error(String message) =>
      BookingResult._(isOk: false, error: message);

  factory BookingResult.clash(BookingConflicts conflicts) =>
      BookingResult._(isOk: false, conflicts: conflicts);
}

// Room bookings. Payments and refunds are receipts linked by
// bookingUuid. Writes go to Hive, then a sync queue, then
// syncData().
class BookingRecordsProvider extends ChangeNotifier {
  static final BookingRecordsProvider _instance =
      BookingRecordsProvider._internal();
  factory BookingRecordsProvider() => _instance;
  BookingRecordsProvider._internal();

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'booking_records';

  // Newest start first.
  List<BookingRecord> bookingsMain = [];

  bool isLoading = false;

  // Bookings visible to the current user:
  // - With Manage Bookings Under Department off (Room Settings), everyone
  //   sees all bookings, whatever their department.
  // - Users with "View All Bookings" see all bookings regardless of department.
  // - Otherwise, departmental separation only (bookings in their department +
  //   bookings in no department). Never filtered by who created them.
  List<BookingRecord> bookings() {
    if (!bookingsByDepartment() ||
        authorization(authorized: Authorizations().viewAllBookings)) {
      return List<BookingRecord>.from(bookingsMain);
    }
    return bookingsMain.where((booking) {
      return returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuid: booking.departmentUuid,
        includeUnassignedWhenDeptSelected: true,
      );
    }).toList();
  }

  List<BookingRecord> bookingsForRoom(String roomUuid) {
    return bookingsMain.where((b) => b.roomUuid == roomUuid).toList();
  }

  BookingRecord? bookingByUuid(String uuid) {
    for (final booking in bookingsMain) {
      if (booking.uuid == uuid) return booking;
    }
    return null;
  }

  bool _hotelOn() => returnShopProvider().isHotelOn();

  // Manage Bookings Under Department (Room Settings), and Manage
  // Departments, both on.
  bool bookingsByDepartment() =>
      returnShopProvider().userShop()?.bookingsByDepartment ?? false;

  // The department a new booking belongs to: the staff's current one,
  // or none when bookings aren't managed under departments.
  DepartmentClass? departmentForNewBooking() =>
      bookingsByDepartment()
          ? returnDepartmentProvider().currentDepartment()
          : null;

  // Lists read bookings() again (after the department rule changed).
  void refreshVisibility() => notifyListeners();

  void clearBookings() {
    bookingsMain.clear();
    _serverReceipts.clear();
    _repairQueue.clear();
    notifyListeners();
  }

  //
  // Local writes
  //

  Future<int> createBooking(
    BookingRecord booking, {
    bool sync = true,
  }) async {
    try {
      booking.updatedAt = DateTime.now();
      // A booking in no department because bookings aren't managed
      // under departments still goes into the staff's open session (the
      // one Book Room checked is open).
      booking.sessionUuid ??= returnBusinessSessionProviderSingle()
          .activeSessionUuidForNewRecord(
            BusinessSessionRecordTypes.bookings,
            booking.departmentUuid ??
                (bookingsByDepartment()
                    ? null
                    : returnDepartmentProvider().currentDepartment()?.uuid),
          );
      await BookingRecordsFunc().put(booking);
      await CreatedBookingRecordsFunc().put(
        CreatedBookingRecord(booking: booking),
      );
      await getBookingsOffline();
      if (sync) syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Creating Booking: $e');
      return 0;
    }
  }

  Future<int> updateBooking(
    BookingRecord booking, {
    bool sync = true,
  }) async {
    try {
      booking.updatedAt = DateTime.now();
      await BookingRecordsFunc().put(booking);
      if (CreatedBookingRecordsFunc().contains(booking.uuid)) {
        await CreatedBookingRecordsFunc().put(
          CreatedBookingRecord(booking: booking),
        );
      } else {
        await UpdatedBookingRecordsFunc().put(
          UpdatedBookingRecord(booking: booking),
        );
      }
      await getBookingsOffline();
      if (sync) syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Updating Booking: $e');
      return 0;
    }
  }

  // Undoes createBooking when the first payment can't be saved. If the
  // booking was already uploaded, its delete is queued instead.
  Future<void> _discardNewBooking(BookingRecord booking) async {
    try {
      await BookingRecordsFunc().delete(booking.uuid);
      await UpdatedBookingRecordsFunc().delete(booking.uuid);
      if (CreatedBookingRecordsFunc().contains(booking.uuid)) {
        await CreatedBookingRecordsFunc().delete(booking.uuid);
      } else {
        await DeletedBookingRecordsFunc().put(
          DeletedBookingRecord(
            bookingUuid: booking.uuid,
            shopId: booking.shopId,
          ),
        );
      }
      await getBookingsOffline();
    } catch (e) {
      await mainLocalLog('Error Discarding Booking: $e');
    }
  }

  //
  // Booking with payments. Every payment is a receipt
  // (salesTypeIndex 4) and every refund a receipt with negative amounts
  // (5), created through ReceiptsProvider.createReceipt like invoice
  // payments. booking.amountPaid is a cached total of those receipts.
  //

  bool _accountAllowed() =>
      returnShopProvider().userShop()?.manageCustomerAccount == true;

  String? _staffName() {
    final user = currentUser();
    return '${user.name} ${user.lastName ?? ''}'.trim();
  }

  RoomClass? _roomOf(BookingRecord booking) =>
      RoomsProvider().roomByUuid(booking.roomUuid);

  // What blocks [booking] (active bookings and unavailable periods of its
  // room). The booking itself is skipped, so an edit doesn't clash with
  // its old dates.
  BookingConflicts conflictsFor(BookingRecord booking) {
    final room = _roomOf(booking);
    if (room == null) {
      return const BookingConflicts(bookings: [], periods: []);
    }
    return bookingConflicts(
      room: room,
      bookings: bookingsForRoom(room.uuid),
      start: booking.start,
      end: booking.end,
      ignoreBookingUuid: booking.uuid,
    );
  }

  // A booking's receipts last read from the server (repairAmountPaid).
  // Receipts are pulled by date window, so older payments may not be on
  // this device; Booking Details shows these too.
  final Map<String, List<TempMainReceipt>> _serverReceipts = {};

  // A booking's receipts (payments and refunds), oldest first: this
  // device's, plus any read from the server, minus those waiting to be
  // deleted. Each receipt once. Sales made from the booking (which also
  // carry its uuid) aren't payments and are left out.
  // Unfiltered: used for balance, refund, and delete-validation logic.
  List<TempMainReceipt> receiptsForBooking(String bookingUuid) {
    final local =
        returnReceiptProviderSingle().receipts
            .where((r) => r.bookingUuid == bookingUuid && r.isBookingReceipt)
            .toList();
    return mergeBookingReceipts(
        server: _serverReceipts[bookingUuid] ?? const [],
        localPending: local,
        pendingDeleteUuids:
            DeletedReceiptsFunc()
                .getReceiptIds()
                .map((d) => d.receiptUuid)
                .toSet(),
      )
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  // Whether the current user can view a payment/refund receipt inside a
  // booking: users with "View All Transaction Records" see all payments;
  // otherwise each staff only sees their own receipts.
  bool canViewBookingReceipt(TempMainReceipt receipt) {
    if (authorization(
      authorized: Authorizations().viewAllTransactionRecords,
    )) {
      return true;
    }
    final currentUid = currentUser().userId;
    if (currentUid == null || currentUid.isEmpty) return false;
    return receipt.staffId == currentUid;
  }

  // Payment and refund receipts on [bookingUuid] (including payments on
  // the booking's invoices) visible to the current user, oldest first.
  List<TempMainReceipt> visiblePaymentsForBooking(String bookingUuid) {
    final all = [
      ...receiptsForBooking(bookingUuid),
      ...invoicePaymentsForBooking(bookingUuid),
    ];
    return all.where(canViewBookingReceipt).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<TempMainReceipt?> _saveReceipt(
    TempMainReceipt receipt,
    BookingRecord booking,
  ) async {
    // When Manage Bookings Under Department is off, booking.departmentUuid is
    // null. Stamp the acting staff's active department onto the payment/refund
    // receipt so the staff sees their own booking payments in Total Sales and
    // Dashboard while other staff's payments stay hidden unless View All
    // Transaction Records is granted.
    if (receipt.departmentUuidNew == null &&
        returnShopProvider().userShop()?.manageDepartments == true) {
      final activeDept = returnDepartmentProvider().currentDepartment();
      if (activeDept != null) {
        receipt.departmentUuidNew = activeDept.uuid;
        receipt.departmentName = activeDept.name;
      }
    }
    final saved = await returnReceiptProviderSingle().createReceipt(receipt);
    if (saved == null) return null;
    await returnEventsLogProvider().createLog(
      returnEventsLogProvider().receiptAdapter(
        saved,
        [booking.roomName],
        1,
        message:
            '${saved.isBookingRefund ? 'Booking Refund' : 'Booking Payment'} '
            '#${saved.uuid!.split('-').first.substring(0, 5).toUpperCase()}',
      ),
    );
    return saved;
  }

  // Creates the booking and, when [entries] add up to more than zero,
  // its first payment receipt. Clashes and the payment are checked
  // first; nothing is saved when either fails.
  //
  // Order: the booking (amount paid 0), then the receipt, then the
  // amount paid. If the app stops after the receipt, the receipt is
  // still queued, so the next sync's repairAmountPaid sets the amount.
  Future<BookingResult> createBookingWithPayment({
    required BookingRecord booking,
    List<PaymentEntry> entries = const [],
    PaymentMethod? selectedBank,
  }) async {
    final dateError = validateBookingDates(
      start: booking.start,
      end: booking.end,
    );
    if (dateError != null) return BookingResult.error(dateError);
    final switchedOff = roomSwitchedOffMessage(_roomOf(booking));
    if (switchedOff != null) return BookingResult.error(switchedOff);
    final conflicts = conflictsFor(booking);
    if (!conflicts.isEmpty) return BookingResult.clash(conflicts);
    booking.amountPaid = 0;
    final total = roundMoney(PaymentBreakdown(entries).total);
    if (total > 0) {
      final error = validateBookingPayment(
        amount: total,
        balance: bookingBalance(booking),
        entries: entries,
        accountBalance: accountBalanceFor(booking.customerUuid),
      );
      if (error != null) return BookingResult.error(error);
    }
    try {
      if (await createBooking(booking, sync: false) != 1) {
        return BookingResult.error(
          'The booking could not be saved. Please try again.',
        );
      }
      TempMainReceipt? receipt;
      if (total > 0) {
        final user = currentUser();
        receipt = await _saveReceipt(
          buildBookingPaymentReceipt(
            booking: booking,
            entries: entries,
            uuid: uuidGen(),
            createdAt: DateTime.now(),
            staffId: user.userId ?? AuthService().currentUser,
            staffName: _staffName(),
            selectedBank: selectedBank,
          ),
          booking,
        );
        if (receipt == null) {
          await _discardNewBooking(booking);
          return BookingResult.error(
            'The payment could not be saved, so the booking was not created. Please try again.',
          );
        }
        booking = booking.copyWith(amountPaid: total);
        await updateBooking(booking, sync: false);
        await returnReceiptProviderSingle().loadReceiptsOffline(shopId());
      }
      syncData();
      return BookingResult.ok(booking: booking, receipt: receipt);
    } catch (e) {
      await mainLocalLog('Error Creating Booking With Payment: $e');
      return BookingResult.error(
        'The booking could not be saved. Please try again.',
      );
    }
  }

  // The customer's account balance when Account can be used (a saved
  // customer and Manage Customer Account on), else null.
  double? accountBalanceFor(String? customerUuid) {
    if (!_accountAllowed() || customerUuid == null) return null;
    for (final customer in returnCustomersSingle().customers) {
      if (customer.uuid == customerUuid) {
        return customer.getBalance();
      }
    }
    return null;
  }

  // The room's Available switch is off: it can't take new bookings (or
  // bookings moved into it) until it's turned back on.
  String? roomSwitchedOffMessage(RoomClass? room) {
    if (room == null) return 'This room no longer exists.';
    if (room.isAvailable) return null;
    final reason = room.unavailableReason?.trim();
    return '${room.name} is Unavailable${reason == null || reason.isEmpty ? '' : ' ($reason)'}. Make it available on Room Details first.';
  }

  // A later payment on the booking. Not allowed once it's cancelled.
  Future<BookingResult> addPayment({
    required BookingRecord booking,
    required List<PaymentEntry> entries,
    PaymentMethod? selectedBank,
    String? comment,
  }) async {
    if (booking.isCancelled) {
      return BookingResult.error('A cancelled booking can\'t take payments.');
    }
    final total = roundMoney(PaymentBreakdown(entries).total);
    final error = validateBookingPayment(
      amount: total,
      balance: bookingBalance(booking),
      entries: entries,
      accountBalance: accountBalanceFor(booking.customerUuid),
    );
    if (error != null) return BookingResult.error(error);
    try {
      final user = currentUser();
      final receipt = await _saveReceipt(
        buildBookingPaymentReceipt(
          booking: booking,
          entries: entries,
          uuid: uuidGen(),
          createdAt: DateTime.now(),
          staffId: user.userId ?? AuthService().currentUser,
          staffName: _staffName(),
          selectedBank: selectedBank,
          comment: comment,
        ),
        booking,
      );
      if (receipt == null) {
        return BookingResult.error(
          'The payment could not be saved. Please try again.',
        );
      }
      final updated = booking.copyWith(
        amountPaid: roundMoney(booking.paid + total),
      );
      await updateBooking(updated, sync: false);
      await returnReceiptProviderSingle().loadReceiptsOffline(shopId());
      syncData();
      return BookingResult.ok(booking: updated, receipt: receipt);
    } catch (e) {
      await mainLocalLog('Error Adding Booking Payment: $e');
      return BookingResult.error(
        'The payment could not be saved. Please try again.',
      );
    }
  }

  // Saves edited dates, room, type, rate or amount. Payments are kept;
  // the amount can go below what was paid (shown as overpaid).
  //
  // Amount paid, status, room service and the customer come from the
  // stored booking, not the form's copy: a payment, refund, cancel, room
  // service record or customer change may have been saved since the
  // form opened. (The form doesn't change the customer.)
  Future<BookingResult> editBooking(
    BookingRecord edited, {
    bool revertCheckIn = false,
  }) async {
    final previous = bookingByUuid(edited.uuid);
    if (previous == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    if (!previous.holdsRoom) {
      return BookingResult.error(
        'Only an active or reserved booking can be changed.',
      );
    }
    final shouldRevert = revertCheckIn && previous.isCheckedIn;
    edited = edited.copyWith(
      amountPaid: previous.paid,
      status: shouldRevert ? BookingStatus.reserved : previous.status,
    );
    // Set directly: copyWith can't set these back to null.
    if (shouldRevert) {
      edited.checkedInAt = null;
    }
    edited.roomServices = previous.roomServices;
    edited.customerUuid = previous.customerUuid;
    edited.customerName = previous.customerName;
    final dateError = validateBookingDates(
      start: edited.start,
      end: edited.end,
    );
    if (dateError != null) return BookingResult.error(dateError);
    // Moving into a switched-off room is blocked; date changes in the
    // same room aren't (the booking already holds it).
    if (previous.roomUuid != edited.roomUuid) {
      final switchedOff = roomSwitchedOffMessage(_roomOf(edited));
      if (switchedOff != null) return BookingResult.error(switchedOff);
    }
    final conflicts = conflictsFor(edited);
    if (!conflicts.isEmpty) return BookingResult.clash(conflicts);
    if (await updateBooking(edited) != 1) {
      return BookingResult.error(
        'The booking could not be saved. Please try again.',
      );
    }
    if (previous.roomUuid != edited.roomUuid) await _markLeftRoom(previous);
    return BookingResult.ok(booking: edited);
  }

  // Reverts a mistakenly checked-in booking back to Reserved (not checked in)
  // without checking the guest out or touching any payments/orders.
  Future<BookingResult> undoCheckIn(BookingRecord shown) async {
    final booking = bookingByUuid(shown.uuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    if (!booking.isCheckedIn) {
      return BookingResult.error(
        'Only a checked-in booking can be reverted to Reserved.',
      );
    }
    final updated = booking.copyWith(status: BookingStatus.reserved);
    // Clear checkedInAt explicitly (copyWith preserves non-null values).
    updated.checkedInAt = null;
    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'Could not undo check-in. Please try again.',
      );
    }
    await mainLocalLog(
      'Booking ${booking.uuid} check-in undone (reverted to Reserved).',
    );
    return BookingResult.ok(booking: updated);
  }

  // Admin metadata edit on a booking record (Creator, Department, Created Time,
  // Check-In Date/Time, Check-Out Date/Time). Preserves all payments, totals,
  // room services, and customer details, and logs an audit event.
  Future<BookingResult> adminEditBooking({
    required BookingRecord booking,
    required String? staffId,
    required String? staffName,
    required bool updateDepartment,
    required String? departmentUuid,
    required String? departmentName,
    required DateTime createdAt,
    required DateTime start,
    required DateTime end,
    bool updateAmount = false,
    double? newSubtotal,
    double? newAmount,
    int? newBilledHours,
    bool? isCustomAmount,
  }) async {
    final previous = bookingByUuid(booking.uuid);
    if (previous == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    if (!end.isAfter(start)) {
      return BookingResult.error(
        'Check-out date & time must be after check-in date & time.',
      );
    }

    final startChanged = start != previous.start;
    final endChanged = end != previous.end;

    final updated = previous.copyWith(
      start: start,
      end: end,
      checkedInAt:
          previous.checkedInAt != null && startChanged
              ? start
              : previous.checkedInAt,
      checkedOutAt:
          previous.checkedOutAt != null && endChanged
              ? end
              : previous.checkedOutAt,
      subtotal:
          updateAmount && newSubtotal != null
              ? roundMoney(newSubtotal)
              : previous.subtotal,
      amount:
          updateAmount && newAmount != null
              ? roundMoney(newAmount)
              : previous.amount,
      billedHours:
          updateAmount && newBilledHours != null
              ? newBilledHours
              : previous.billedHours,
      isCustomAmount:
          updateAmount && isCustomAmount != null
              ? isCustomAmount
              : previous.isCustomAmount,
      amountPaid: previous.paid,
      status: previous.status,
    );
    updated.staffId = staffId;
    updated.staffName = staffName;
    updated.createdAt = createdAt;
    if (updateDepartment) {
      updated.departmentUuid = departmentUuid;
      updated.departmentName = departmentName;
    }
    updated.roomServices = previous.roomServices;
    updated.customerUuid = previous.customerUuid;
    updated.customerName = previous.customerName;

    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'Could not update this booking. Please try again.',
      );
    }

    final actingName = _staffName() ?? 'Admin';
    final ref = previous.uuid.split('-').first.toUpperCase();
    await returnEventsLogProvider().createLog(
      TempEventLogClass(
        shopId: previous.shopId,
        tableName: tableName,
        title: 'Admin Booking Edit #$ref',
        event: 'updated',
        message:
            'Edited by $actingName · '
            'Staff: ${previous.staffName ?? 'Unknown'} → ${staffName ?? 'Unknown'}'
            '${updateDepartment ? ' · Dept: ${previous.departmentName ?? 'None'} → ${departmentName ?? 'None'}' : ''}'
            ' · Created: ${formatDateWithTime(createdAt)}'
            ' · Check-In: ${formatDateWithTime(start)}'
            ' · Check-Out: ${formatDateWithTime(end)}'
            '${updateAmount ? ' · Amount: ${formatLargeNumberDouble(previous.amount)} → ${formatLargeNumberDouble(updated.amount)}' : ''}',
        amount: updated.amount,
        staffName: actingName,
        departmentName: updated.departmentName,
        departmentUuid: updated.departmentUuid,
      ),
    );
    return BookingResult.ok(booking: updated);
  }

  // Maximum amount that can be waived from [booking]'s room/overstay balance.
  double waivableBalanceFor(BookingRecord booking) {
    if (booking.isCancelled) return 0;
    final money = bookingMoneyFor(booking);
    if (!money.owes) return 0;
    final maxFromRoom = roundMoney(booking.amount + booking.overstayCharge);
    return roundMoney(money.roomBalance.clamp(0.0, maxFromRoom).toDouble());
  }

  // Waives [amount] from [booking]'s balance (reduces overstay charge first,
  // then room amount) without creating a payment receipt. Preserves all
  // existing payments and records an audit note.
  Future<BookingResult> waiveBalance({
    required BookingRecord booking,
    required double amount,
  }) async {
    final previous = bookingByUuid(booking.uuid);
    if (previous == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    if (previous.isCancelled) {
      return BookingResult.error(
        'Balance cannot be waived on a cancelled booking.',
      );
    }
    final waive = roundMoney(amount);
    if (waive <= bookingMoneyTolerance) {
      return BookingResult.error('Enter an amount greater than 0.');
    }
    final maxWaive = waivableBalanceFor(previous);
    if (waive > maxWaive + bookingMoneyTolerance) {
      return BookingResult.error(
        'Waive amount cannot exceed the remaining balance (${formatLargeNumberDouble(maxWaive)}).',
      );
    }

    final currentOverstay = previous.overstayCharge;
    final fromOverstay = waive < currentOverstay ? waive : currentOverstay;
    final newOverstay = roundMoney(currentOverstay - fromOverstay);
    final remaining = roundMoney(waive - fromOverstay);
    final newAmount = roundMoney(
      (previous.amount - remaining).clamp(0.0, double.infinity).toDouble(),
    );

    final staffName = _staffName();
    final note =
        'Balance waived: ${formatLargeNumberDouble(waive)} on '
        '${formatDateWithTime(DateTime.now())}'
        '${staffName != null && staffName.isNotEmpty ? ' by $staffName' : ''}';
    final existingComment = previous.comment?.trim() ?? '';
    final combinedComment =
        existingComment.isEmpty ? note : '$existingComment\n$note';

    final updated = previous.copyWith(
      amount: newAmount,
      subtotal: newAmount,
      isCustomAmount: true,
      overstayAmount: previous.overstayAmount == null ? null : newOverstay,
      comment: combinedComment,
      amountPaid: previous.paid,
      status: previous.status,
    );
    updated.roomServices = previous.roomServices;
    updated.customerUuid = previous.customerUuid;
    updated.customerName = previous.customerName;

    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'Could not waive balance. Please try again.',
      );
    }
    final ref = previous.uuid.split('-').first;
    final department = returnDepartmentProvider().currentDepartment();
    await returnEventsLogProvider().createLog(
      TempEventLogClass(
        shopId: previous.shopId,
        tableName: 'booking_records',
        title: previous.roomName,
        event: 'updated',
        message:
            'Waived Booking Balance #${(ref.length > 5 ? ref.substring(0, 5) : ref).toUpperCase()}: '
            '${formatLargeNumberDouble(waive)}',
        amount: waive,
        staffName: staffName,
        departmentName: department?.name,
        departmentUuid: department?.uuid,
      ),
    );
    return BookingResult.ok(booking: updated);
  }

  // Changes the room on an active or reserved booking while preserving
  // all existing payments, receipts, room services, and customer details.
  // Supports both Simple Room Swap and Split Billing (old room + new room).
  Future<BookingResult> changeRoom({
    required BookingRecord booking,
    required RoomClass newRoom,
    required double newSubtotal,
    required double newAmount,
    int? rateUnit,
    String? ratePriceUuid,
    String? rateName,
    double? rateValue,
    bool isCustomRate = false,
    bool isCustomAmount = false,
    double? discount,
    int? discountType,
    String? transferNote,
  }) async {
    final previous = bookingByUuid(booking.uuid);
    if (previous == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    if (!previous.holdsRoom) {
      return BookingResult.error(
        'Only an active or reserved booking can change rooms.',
      );
    }
    if (previous.roomUuid == newRoom.uuid) {
      return BookingResult.error('The booking is already in ${newRoom.name}.');
    }
    final switchedOff = roomSwitchedOffMessage(newRoom);
    if (switchedOff != null) return BookingResult.error(switchedOff);

    final existingComment = previous.comment?.trim() ?? '';
    final note = transferNote?.trim() ?? '';
    final combinedComment =
        note.isEmpty
            ? previous.comment
            : existingComment.isEmpty
            ? note
            : '$existingComment\n$note';

    final edited = previous.copyWith(
      roomUuid: newRoom.uuid,
      roomName: newRoom.name,
      rateUnit: rateUnit,
      ratePriceUuid: ratePriceUuid,
      rateName: rateName,
      rateValue: rateValue,
      isCustomRate: isCustomRate,
      subtotal: roundMoney(newSubtotal),
      discount: discount,
      discountType: discountType,
      isCustomAmount: isCustomAmount,
      amount: roundMoney(newAmount),
      comment: combinedComment,
      amountPaid: previous.paid,
      status: previous.status,
    );
    // Preserve nullable fields explicitly.
    edited.roomServices = previous.roomServices;
    edited.customerUuid = previous.customerUuid;
    edited.customerName = previous.customerName;

    final conflicts = conflictsFor(edited);
    if (!conflicts.isEmpty) return BookingResult.clash(conflicts);
    if (await updateBooking(edited) != 1) {
      return BookingResult.error(
        'The room change could not be saved. Please try again.',
      );
    }
    await _markLeftRoom(previous);
    await mainLocalLog(
      'Booking ${previous.uuid} room changed: ${previous.roomName} -> ${newRoom.name} '
      '(amount ${previous.amount} -> ${edited.amount})',
    );
    return BookingResult.ok(booking: edited);
  }

  // Check Out and Cancel wait until the booking's New Order and Order
  // Service carts are checked out or discarded: once the booking stops
  // holding the room, neither can be opened, so their lines would stay in
  // the carts for good.
  String? _newOrderPendingError(String bookingUuid) {
    final sales = returnSalesProvider();
    final pending = pendingBookingCartText(
      items: sales.bookingCartItemCount(bookingUuid),
      services: sales.bookingCartItemCount(
        bookingUuid,
        kind: BookingCartKind.services,
      ),
    );
    return pending == null ? null : '${pending.title}.';
  }

  // Ends the booking now (never later than the booked end) and frees the
  // room. When money is still owed, the amount is worked out again for
  // the time stayed, never below what was paid (checkOutFor). Works on
  // the stored booking, so a payment or cancel saved since the page
  // opened is kept.
  //
  // [overstay]: the charge staff were shown for leaving late
  // (overstayChargeOf), and [overstayAmount] what they chose: the amount
  // to add to the bill, or 0 to skip it. Left out when the booking has
  // since been extended past now.
  Future<BookingResult> checkOut(
    BookingRecord shown, {
    OverstayCharge? overstay,
    double overstayAmount = 0,
  }) async {
    final booking = bookingByUuid(shown.uuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    final orderError = _newOrderPendingError(booking.uuid);
    if (orderError != null) return BookingResult.error(orderError);
    final now = DateTime.now();
    if (!canCheckOut(booking, now)) {
      return BookingResult.error(
        booking.holdsRoom
            ? 'This booking hasn\'t started yet, so it can\'t be checked out.'
            : 'Only an active booking can be checked out.',
      );
    }
    if (overstayAmount < 0) {
      return BookingResult.error('The overstay charge can\'t be below 0.');
    }
    final minutesOver = now.difference(booking.end).inMinutes;
    final decided = minutesOver > 0 ? overstay : null;
    final out = checkOutFor(booking, now);
    final updated = booking.copyWith(
      status: BookingStatus.checkedOut,
      end: out.end,
      amount: out.amount,
      billedHours: out.billedHours,
      subtotal: out.subtotal,
      checkedOutAt: now,
      // The time the charge was worked out for, so both agree.
      overstayMinutes:
          decided?.minutes ?? (minutesOver > 0 ? minutesOver : null),
      overstayAmount: decided == null ? null : roundMoney(overstayAmount),
    );
    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'The booking could not be checked out. Please try again.',
      );
    }
    if (decided != null) await _logOverstay(updated, decided);
    await returnRoomsProvider().markNeedsCleaning(updated.roomUuid);
    return BookingResult.ok(booking: updated);
  }

  // What checking [booking] out now would charge for leaving late. Null
  // by its booked end and within the hotel's configured grace period.
  OverstayCharge? overstayChargeOf(BookingRecord booking) => overstayChargeFor(
    booking: booking,
    prices: _roomOf(booking)?.getPrices() ?? const [],
    now: DateTime.now(),
    graceMinutes:
        returnShopProvider().userShop()?.effectiveOverstayGraceMinutes ?? 0,
  );

  // Who charged, changed or skipped it, and what was suggested.
  Future<void> _logOverstay(
    BookingRecord booking,
    OverstayCharge suggested,
  ) async {
    final amount = booking.overstayCharge;
    final department = returnDepartmentProvider().currentDepartment();
    final ref = booking.uuid.split('-').first;
    await returnEventsLogProvider().createLog(
      TempEventLogClass(
        shopId: booking.shopId,
        tableName: 'booking_records',
        title: booking.roomName,
        event: 'updated',
        message:
            'Overstay Charge #${(ref.length > 5 ? ref.substring(0, 5) : ref).toUpperCase()} '
            '(${overstayTimeText(suggested.minutes)}): '
            '${amount > 0 ? 'added ${formatLargeNumberDouble(amount)}' : 'skipped'}, '
            '${suggested.amount == null ? 'no price to suggest' : 'suggested ${formatLargeNumberDouble(suggested.amount!)}'}',
        amount: amount,
        staffName: _staffName(),
        departmentName: department?.name,
        departmentUuid: department?.uuid,
      ),
    );
  }

  // A guest who was in the room is no longer in it, other than by check
  // out: moved to another room, or the stay was cancelled.
  Future<void> _markLeftRoom(BookingRecord stay) async {
    if (!stay.isCheckedIn || stay.start.isAfter(DateTime.now())) return;
    await returnRoomsProvider().markNeedsCleaning(stay.roomUuid);
  }

  Future<BookingResult> checkIn(
    BookingRecord shown, {
    int? billingMode,
    double? extraHoursCustomAmount,
  }) async {
    final booking = bookingByUuid(shown.uuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    if (!booking.isReserved) {
      return BookingResult.error('Only a reserved booking can be checked in.');
    }
    final now = DateTime.now();
    // A guest past check-out who hasn't been checked out still holds the
    // room: nobody else checks in (early or on time) until they leave.
    final overstay = overstayingBookingFor(
      roomUuid: booking.roomUuid,
      bookings: bookingsForRoom(booking.roomUuid),
      now: now,
    );
    if (overstay != null && overstay.uuid != booking.uuid) {
      final name = overstay.customerName?.trim();
      final guest = name == null || name.isEmpty ? 'a guest' : name;
      return BookingResult.error(
        '${booking.roomName} is still occupied by $guest, due out ${formatDateWithTime(overstay.end)}. Check them out first.',
      );
    }
    var updated = booking.copyWith(
      status: BookingStatus.active,
      checkedInAt: now,
    );
    // Early only when the start is more than bookingCheckInTolerance
    // away: a walk-in checked in right after Book Room keeps its start
    // and price (a short-time stay would otherwise gain an hour).
    if (!startsNow(booking.start, now)) {
      final early = updated.copyWith(start: now);
      final room = _roomOf(early);
      if (room != null) {
        final switchedOff = roomSwitchedOffMessage(room);
        if (switchedOff != null) return BookingResult.error(switchedOff);
      }
      final conflicts = conflictsFor(early);
      if (!conflicts.isEmpty) return BookingResult.clash(conflicts);
      if (room != null && !booking.isCustomAmount) {
        final effectiveBillingMode =
            billingMode ??
            booking.billingMode ??
            returnShopProvider().userShop()?.effectiveDefaultEarlyCheckInBillingMode ??
            FullTimeBillingMode.roundUp;
        final effectiveCustomExtra =
            effectiveBillingMode == FullTimeBillingMode.customAmount
                ? (extraHoursCustomAmount ??
                    booking.extraHoursCustomAmount ??
                    returnShopProvider().userShop()?.defaultEarlyCheckInCustomAmount)
                : null;
        final priced = priceBooking(
          prices: room.getPrices(),
          start: now,
          end: booking.end,
          bookingType: booking.bookingType,
          billingMode: effectiveBillingMode,
          selectedPriceUuid:
              booking.isCustomRate ? booking.ratePriceUuid : null,
          discount: booking.discount,
          discountType:
              booking.discountType ?? BookingDiscountType.percentage,
          extraHoursCustomAmount: effectiveCustomExtra,
          allowCustomAmount: false,
        );
        if (priced.hasRate) {
          updated = early.copyWith(
            billedHours: priced.billedHours,
            subtotal: priced.subtotal,
            amount: priced.total,
            billingMode: effectiveBillingMode,
            extraHoursCustomAmount: effectiveCustomExtra,
          );
        } else {
          updated = early;
        }
      } else {
        updated = early;
      }
    }
    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'The booking could not be checked in. Please try again.',
      );
    }
    return BookingResult.ok(booking: updated);
  }

  Future<BookingResult> markNoShow(BookingRecord shown) async {
    final booking = bookingByUuid(shown.uuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    if (!booking.isReserved) {
      return BookingResult.error('Only a reserved booking can be marked no-show.');
    }
    final orderError = _newOrderPendingError(booking.uuid);
    if (orderError != null) return BookingResult.error(orderError);
    final updated = booking.copyWith(status: BookingStatus.noShow);
    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'The booking could not be updated. Please try again.',
      );
    }
    return BookingResult.ok(booking: updated);
  }

  //
  // Orders (Booking Details): sales, invoices and orders made from the
  // booking with New Order.
  //

  // This device's records for [bookingUuid], newest first.
  List<BookingOrderEntry> ordersForBooking(String bookingUuid) {
    return bookingOrderEntries(
      bookingUuid: bookingUuid,
      receipts: returnReceiptProviderSingle().receipts,
      invoices: returnInvoicesProvider().invoicesMain,
      orders: returnOrdersProvider().orders,
    );
  }

  // Every booking's orders on this device, by booking uuid: built once
  // for a list of bookings (bookingMoneyFor).
  Map<String, List<BookingOrderEntry>> bookingOrdersIndex() {
    return bookingOrderEntriesByBooking(
      receipts: returnReceiptProviderSingle().receipts,
      invoices: returnInvoicesProvider().invoicesMain,
      orders: returnOrdersProvider().orders,
    );
  }

  // The room plus its orders: Room, Items, Total, Paid and Balance.
  // [index] (bookingOrdersIndex) saves reading every record per booking
  // in a list.
  BookingMoney bookingMoneyFor(
    BookingRecord booking, {
    Map<String, List<BookingOrderEntry>>? index,
  }) {
    return bookingMoneyOf(
      booking,
      index == null
          ? ordersForBooking(booking.uuid)
          : index[booking.uuid] ?? const [],
    );
  }

  // Payments on the booking's invoices (made on the invoice page or by
  // Add Payment), oldest first. Shown with the booking's own payments.
  List<TempMainReceipt> invoicePaymentsForBooking(String bookingUuid) {
    final invoices = {
      for (final e in ordersForBooking(bookingUuid))
        if (e.kind == BookingOrderKind.invoice) e.uuid,
    };
    if (invoices.isEmpty) return [];
    return returnReceiptProviderSingle().receipts
        .where((r) => invoices.contains(r.invoiceUuid))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  // Add Payment: checked against the combined balance (the room plus the
  // invoices), then settles the booking's unpaid invoices, oldest first,
  // then the room (allocateBookingPayment). Each invoice it reaches gets
  // its own invoice payment receipt, as paying on the invoice page does;
  // the rest is one booking payment.
  //
  // If one part fails, the parts before it stay saved and the message
  // says how much was recorded.
  //
  // [banks]: the custom banks the payment used, in the order added. Each
  // receipt saves the one custom bank among its own part's entries
  // (bookingPartSelectedBank).
  Future<BookingResult> addPaymentWithOrders({
    required BookingRecord booking,
    required List<PaymentEntry> entries,
    List<PaymentMethod> banks = const [],
  }) async {
    if (booking.isCancelled) {
      return BookingResult.error('A cancelled booking can\'t take payments.');
    }
    final orders = ordersForBooking(booking.uuid);
    final money = bookingMoneyOf(booking, orders);
    final total = roundMoney(PaymentBreakdown(entries).total);
    final error = validateBookingPayment(
      amount: total,
      balance: money.balance,
      entries: entries,
      accountBalance: accountBalanceFor(booking.customerUuid),
    );
    if (error != null) return BookingResult.error(error);
    final parts = allocateBookingPayment(
      entries: entries,
      orders: orders,
      roomBalance: money.roomBalance,
    );
    final accountError = bookingPaymentAccountError(
      parts: parts,
      customerUuid: booking.customerUuid,
    );
    if (accountError != null) return BookingResult.error(accountError);

    var saved = 0.0;
    BookingResult partlySaved() => BookingResult.error(
      saved <= 0
          ? 'The payment could not be saved. Please try again.'
          : 'Only ${formatLargeNumberDouble(saved)} of the payment was saved. Check Payments and Orders before adding the rest.',
    );
    PaymentMethod? bankFor(BookingPaymentPart part) =>
        bookingPartSelectedBank(part.entries, banks);

    TempMainReceipt? roomReceipt;
    var updated = booking;
    for (final part in parts) {
      if (part.isRoom) {
        final result = await addPayment(
          booking: bookingByUuid(booking.uuid) ?? booking,
          entries: part.entries,
          selectedBank: bankFor(part),
        );
        if (!result.isOk) {
          if (saved > 0) syncData();
          return partlySaved();
        }
        roomReceipt = result.receipt;
        updated = result.booking ?? updated;
      } else {
        final invoice = part.invoice!.invoice!;
        final amounts = PaymentBreakdown(part.entries);
        final currentDept = returnDepartmentProvider().currentDepartment();
        final ok = await returnInvoicesProvider().makeInvoicePayment(
          invoice: invoice,
          salesRecords: invoice.getItemsNoVoid() ?? [],
          currentPayment: part.total,
          cashAmount: amounts.cash,
          bankAmount: amounts.bank,
          customerAmount: amounts.account,
          entries: part.entries,
          entriesBank: bankFor(part),
          isMultiple: true,
          collectorDepartmentUuid: currentDept?.uuid ?? booking.departmentUuid,
          collectorDepartmentName: currentDept?.name ?? booking.departmentName,
        );
        if (ok != 1) {
          if (saved > 0) syncData();
          return partlySaved();
        }
      }
      saved = roundMoney(saved + part.total);
    }
    // addPayment syncs; invoice payments alone don't.
    if (roomReceipt == null) syncData();
    notifyListeners();
    return BookingResult.ok(booking: updated, receipt: roomReceipt);
  }

  // Online: reads the booking's sales, invoices and orders from the server
  // (records are otherwise loaded by date, so older ones may be missing
  // here), with the invoices' payments and the orders' deliveries, into
  // the receipts, invoices and orders lists. Does nothing offline.
  Future<void> loadBookingOrders(String bookingUuid) async {
    if (!_hotelOn()) return;
    try {
      if (!await connectivity.isOnline()) return;
      final sales = await supabase
          .from('receipts')
          .select('uuid')
          .eq('shop_id', shopId())
          .eq('booking_uuid', bookingUuid)
          .eq('sale_type_index', 1);
      final invoices = await supabase
          .from('invoices')
          .select('invoice_uuid')
          .eq('shop_id', shopId())
          .eq('booking_uuid', bookingUuid);
      final orders = await supabase
          .from('orders')
          .select('uuid')
          .eq('shop_id', shopId())
          .eq('booking_uuid', bookingUuid);
      final orderUuids = [for (final o in orders) o['uuid'] as String];
      final deliveries =
          orderUuids.isEmpty
              ? const <Map<String, dynamic>>[]
              : await supabase
                  .from('receipts')
                  .select('uuid')
                  .eq('shop_id', shopId())
                  .inFilter('order_uuid', orderUuids);
      final receiptsProvider = returnReceiptProviderSingle();
      for (final row in [...sales, ...deliveries]) {
        await receiptsProvider.loadSingleReceipt(uuid: row['uuid'] as String);
      }
      for (final row in invoices) {
        // Also loads the invoice's payment receipts.
        await returnInvoicesProvider().loadSingleInvoice(
          uuid: row['invoice_uuid'] as String,
        );
      }
      for (final uuid in orderUuids) {
        await returnOrdersProvider().loadSingleOrder(uuid: uuid);
      }
    } catch (e) {
      await mainLocalLog('Error Loading Booking Orders: $e');
    }
  }

  //
  // Delete Booking (Booking Details): only once cancelled or checked out.
  //

  // "Also delete payments and orders" needs to be online, so the
  // booking's records made on other devices (or older than this device
  // keeps) are read from the server and deleted too. Tests replace it.
  @visibleForTesting
  Future<bool> Function()? deleteRecordsOnlineCheck;

  Future<bool> canDeleteRecordsOnline() =>
      (deleteRecordsOnlineCheck ?? connectivity.isOnline)();

  // Why "Also delete payments and orders" can't be done offline.
  static const deleteRecordsOfflineMessage =
      'Deleting its payments and orders too needs an internet connection, so the ones made on other devices are found. Nothing was deleted. Connect and try again, or delete the booking on its own.';

  // What "Also delete payments and orders" would remove: this device's
  // records for the booking, plus its payments read from the server.
  BookingDeleteRecords deleteRecordsFor(String bookingUuid) {
    return BookingDeleteRecords(
      bookingReceipts: receiptsForBooking(bookingUuid),
      orders: ordersForBooking(bookingUuid),
    );
  }

  // Deletes the booking, and its New Order cart if it has one. With
  // [withRecords], first everything deleteRecordsFor lists, each the way
  // its own Delete does it:
  //   sales: deleteReceipt (items back in stock);
  //   invoices: their payments without touching stock, then deleteInvoice
  //     (items back in stock once, not again for each payment);
  //   orders: each delivery with deleteDeliveryReceipt (items back in
  //     stock), then deleteOrder;
  //   payments and refunds: deleteReceiptWithoutUpdatingInventory
  //     (Account amounts go back to, or come off, the customer's account).
  // [withRecords] needs to be online (the booking's older records and
  // those made on other devices are read from the server first) and the
  // delete permission for each kind of record removed; otherwise nothing
  // is deleted. If any of them can't be deleted, the booking is kept so a
  // retry finds the rest. Without [withRecords] they stay, still carrying the
  // booking's uuid (their pages cope with the booking being gone).
  Future<BookingResult> deleteBooking(
    BookingRecord shown, {
    bool withRecords = false,
  }) async {
    final booking = bookingByUuid(shown.uuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    final blocked = deleteBookingBlockedReason(booking);
    if (blocked != null) return BookingResult.error(blocked);
    if (withRecords) {
      String? missingText(BookingDeleteRecords records) {
        final missing = records.missingDeletePermissions(
          (permission) => authorization(authorized: permission),
        );
        if (missing.isEmpty) return null;
        return 'Deleting its payments and orders too needs ${permissionsText(missing)}, which you don\'t have. Nothing was deleted; you can delete the booking on its own.';
      }

      final before = missingText(deleteRecordsFor(booking.uuid));
      if (before != null) return BookingResult.error(before);
      if (!await canDeleteRecordsOnline()) {
        return BookingResult.error(deleteRecordsOfflineMessage);
      }
      await refreshBookingPayments(booking.uuid);
      await loadBookingOrders(booking.uuid);
      final records = deleteRecordsFor(booking.uuid);
      // The server may have had kinds this device didn't.
      final after = missingText(records);
      if (after != null) return BookingResult.error(after);
      if (!await _deleteBookingRecords(records)) {
        syncData();
        return BookingResult.error(
          'Some of its payments or orders could not be deleted, so the booking was kept. What was deleted stays deleted; please try again.',
        );
      }
    }
    try {
      await returnSalesProvider().discardBookingCart(booking.uuid);
      await BookingRecordsFunc().delete(booking.uuid);
      await UpdatedBookingRecordsFunc().delete(booking.uuid);
      if (CreatedBookingRecordsFunc().contains(booking.uuid)) {
        // Never uploaded: nothing to delete on the server.
        await CreatedBookingRecordsFunc().delete(booking.uuid);
      } else {
        await DeletedBookingRecordsFunc().put(
          DeletedBookingRecord(
            bookingUuid: booking.uuid,
            shopId: booking.shopId,
          ),
        );
      }
      _serverReceipts.remove(booking.uuid);
      _repairQueue.remove(booking.uuid);
      await getBookingsOffline();
      syncData();
      return BookingResult.ok(booking: booking);
    } catch (e) {
      await mainLocalLog('Error Deleting Booking: $e');
      return BookingResult.error(
        'The booking could not be deleted. Please try again.',
      );
    }
  }

  // True when every record was deleted. An invoice or order whose
  // payments or deliveries failed is kept, so none are left without it.
  Future<bool> _deleteBookingRecords(BookingDeleteRecords records) async {
    final receipts = returnReceiptProviderSingle();
    var allDeleted = true;
    List<String> names(List<TempProductSaleRecord> items) =>
        items.map((i) => i.productName).toList();
    Future<bool> withoutStock(TempMainReceipt receipt) async {
      try {
        await receipts.deleteReceiptWithoutUpdatingInventory(receipt: receipt);
        return true;
      } catch (e) {
        await mainLocalLog('Error Deleting Booking Record Receipt: $e');
        return false;
      }
    }

    for (final sale in records.sales) {
      final receipt = sale.receipt!;
      if (await receipts.deleteReceipt(
            receipt,
            names(receipt.getItemsNoVoid()),
          ) !=
          1) {
        allDeleted = false;
      }
    }
    for (final entry in records.invoices) {
      final invoice = entry.invoice!;
      var paymentsDeleted = true;
      final payments =
          receipts.receipts
              .where((r) => r.invoiceUuid == invoice.uuid)
              .toList();
      for (final payment in payments) {
        if (!await withoutStock(payment)) paymentsDeleted = false;
      }
      if (!paymentsDeleted ||
          await returnInvoicesProvider().deleteInvoice(
                invoice,
                names(invoice.getItemsNoVoid() ?? []),
              ) !=
              1) {
        allDeleted = false;
      }
    }
    for (final entry in records.orderEntries) {
      final order = entry.order!;
      var deliveriesDeleted = true;
      final deliveries =
          receipts.receipts.where((r) => r.orderUuid == order.uuid).toList();
      for (final delivery in deliveries) {
        if (await returnOrdersProvider().deleteDeliveryReceipt(
              receipt: delivery,
              records: delivery.getItemsNoVoid(),
              orderUuid: order.uuid,
            ) !=
            1) {
          deliveriesDeleted = false;
        }
      }
      if (!deliveriesDeleted ||
          await returnOrdersProvider().deleteOrder(order, const []) != 1) {
        allDeleted = false;
      }
    }
    for (final receipt in records.bookingReceipts) {
      if (!await withoutStock(receipt)) allDeleted = false;
    }
    return allDeleted;
  }

  //
  // Changing the customer (Booking Details): remove, then add another.
  //

  // What removing the customer would refund to their account: the net
  // Account paid on this booking by that customer.
  double accountRefundFor(BookingRecord booking) =>
      accountRefundOnRemove(booking, receiptsForBooking(booking.uuid));

  // A refund can go to the customer's account (Manage Customer Account
  // on and a saved customer).
  bool canRefundToAccount(BookingRecord booking) =>
      _accountAllowed() && booking.customerUuid != null;

  // Removes the customer from the stored booking. With [refundAccount],
  // what they paid from their account on it ([accountRefundFor]) goes
  // back first as one refund receipt to Account (type 5, credited to
  // their account); their payment receipts are kept. The refund is made
  // while the customer is still on the booking, then the amount paid and
  // the customer are saved together.
  Future<BookingResult> removeCustomer(
    BookingRecord shown, {
    bool refundAccount = false,
  }) async {
    final booking = bookingByUuid(shown.uuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    final blocked = customerChangeBlockedReason(booking);
    if (blocked != null) return BookingResult.error(blocked);
    if (booking.customerUuid == null && booking.customerName == null) {
      return BookingResult.error('This booking has no customer.');
    }
    final refund = refundAccount ? accountRefundFor(booking) : 0.0;
    if (refund > 0 && !canRefundToAccount(booking)) {
      return BookingResult.error(
        'Refunds to a customer account need Manage Customer Account on.',
      );
    }
    try {
      TempMainReceipt? receipt;
      var updated = booking.copyWith(clearCustomer: true);
      if (refund > 0) {
        receipt = await _createRefund(
          booking: booking,
          amount: refund,
          method: PaymentMethods.account,
          comment: 'Customer removed from the booking',
        );
        if (receipt == null) {
          return BookingResult.error(
            'The refund could not be saved, so the customer was not removed. Please try again.',
          );
        }
        updated = updated.copyWith(
          amountPaid: roundMoney(booking.paid - refund),
        );
      }
      if (await updateBooking(updated, sync: false) != 1) {
        if (receipt != null) {
          // The refund is saved: the next sync corrects the amount paid.
          markForRepair(booking.uuid);
          syncData();
          return BookingResult.error(
            'The refund was saved, but the customer could not be removed. Please try again.',
          );
        }
        return BookingResult.error(
          'The customer could not be removed. Please try again.',
        );
      }
      if (receipt != null) {
        await returnReceiptProviderSingle().loadReceiptsOffline(shopId());
      }
      await _syncBookingOrdersCustomer(
        booking.uuid,
        customerUuid: null,
        customerName: null,
        excludeReceiptUuid: receipt?.uuid,
      );
      syncData();
      return BookingResult.ok(booking: updated, receipt: receipt);
    } catch (e) {
      await mainLocalLog('Error Removing Booking Customer: $e');
      return BookingResult.error(
        'The customer could not be removed. Please try again.',
      );
    }
  }

  // Adds a customer to a stored booking that has none (remove the old one
  // first). A saved customer has [customerUuid]; a temporary one only a
  // name.
  Future<BookingResult> setCustomer(
    String bookingUuid, {
    String? customerUuid,
    required String customerName,
    String? customerPhone,
    String? customerIdNumber,
    String? customerAdditionalInfo,
  }) async {
    final booking = bookingByUuid(bookingUuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    final blocked = customerChangeBlockedReason(booking);
    if (blocked != null) return BookingResult.error(blocked);
    if (booking.customerUuid != null || booking.customerName != null) {
      return BookingResult.error(
        'Remove the current customer before adding another.',
      );
    }
    final name = customerName.trim();
    if (name.isEmpty) return BookingResult.error('Enter the customer\'s name.');
    final cleanPhone =
        (customerPhone?.trim().isEmpty ?? true) ? null : customerPhone!.trim();
    final cleanId =
        (customerIdNumber?.trim().isEmpty ?? true)
            ? null
            : customerIdNumber!.trim();
    final cleanAdditionalInfo =
        (customerAdditionalInfo?.trim().isEmpty ?? true)
            ? null
            : customerAdditionalInfo!.trim();
    final updated = booking.copyWith(
      customerUuid: customerUuid,
      customerName: name,
      customerPhone: cleanPhone,
      customerIdNumber: cleanId,
      customerAdditionalInfo: cleanAdditionalInfo,
    );
    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'The customer could not be added. Please try again.',
      );
    }
    await _syncBookingOrdersCustomer(
      booking.uuid,
      customerUuid: customerUuid,
      customerName: name,
    );
    syncData();
    return BookingResult.ok(booking: updated);
  }

  Future<void> _syncBookingOrdersCustomer(
    String bookingUuid, {
    required String? customerUuid,
    required String? customerName,
    String? excludeReceiptUuid,
  }) async {
    try {
      final invoicesProvider = returnInvoicesProvider();
      final invoiceUuids = <String>{};
      for (final inv in invoicesProvider.invoicesMain.where(
        (i) => i.bookingUuid == bookingUuid,
      )) {
        if (inv.uuid != null) invoiceUuids.add(inv.uuid!);
        inv.customerUuid = customerUuid;
        inv.customerName = customerName;
        await invoicesProvider.updateInvoice(invoice: inv);
      }

      final ordersProvider = returnOrdersProvider();
      final orderUuids = <String>{};
      for (final ord in ordersProvider.orders.where(
        (o) => o.bookingUuid == bookingUuid,
      )) {
        if (ord.uuid != null) orderUuids.add(ord.uuid!);
        ord.customerId = customerUuid;
        ord.customerName = customerName;
        await ordersProvider.updateOrder(order: ord);
      }

      final receiptsProvider = returnReceiptProviderSingle();
      final matchingReceipts =
          receiptsProvider.receipts.where((r) {
            if (excludeReceiptUuid != null && r.uuid == excludeReceiptUuid) {
              return false;
            }
            if (r.bookingUuid == bookingUuid) return true;
            if (r.invoiceUuid != null && invoiceUuids.contains(r.invoiceUuid)) {
              return true;
            }
            if (r.orderUuid != null && orderUuids.contains(r.orderUuid)) {
              return true;
            }
            return false;
          }).toList();
      for (final rec in matchingReceipts) {
        rec.customerUuid = customerUuid;
        rec.customerName = customerName;
        if (customerUuid == null && customerName == null) {
          rec.customerId = null;
        }
        await receiptsProvider.updateReceipt(rec);
      }
    } catch (e) {
      await mainLocalLog('Error Syncing Booking Orders Customer: $e');
    }
  }

  // Room service (Booking Details): adds [record], or replaces the one
  // with its uuid. Works on the stored booking, so a payment or check-out
  // saved since the page opened is kept. Not on a cancelled booking.
  Future<BookingResult> saveRoomService(
    String bookingUuid,
    BookingRoomService record,
  ) async {
    final booking = bookingByUuid(bookingUuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    final room = RoomsProvider().roomByUuid(booking.roomUuid);
    final blocked = roomServiceBlockedReason(
      booking,
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (blocked != null) return BookingResult.error(blocked);
    final updated = booking.copyWith(
      roomServices: withRoomService(booking.getRoomServices(), record),
    );
    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'The room service could not be saved. Please try again.',
      );
    }
    return BookingResult.ok(booking: updated);
  }

  Future<BookingResult> removeRoomService(
    String bookingUuid,
    String recordUuid,
  ) async {
    final booking = bookingByUuid(bookingUuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    final room = RoomsProvider().roomByUuid(booking.roomUuid);
    final blocked = roomServiceBlockedReason(
      booking,
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (blocked != null) return BookingResult.error(blocked);
    final removed =
        booking
            .getRoomServices()
            .where((r) => r.uuid == recordUuid)
            .firstOrNull;
    final updated = booking.copyWith(
      roomServices:
          booking
              .getRoomServices()
              .where((r) => r.uuid != recordUuid)
              .toList(),
    );
    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'The room service could not be removed. Please try again.',
      );
    }
    if (removed?.receiptUuid != null) {
      final receipt =
          receiptsForBooking(bookingUuid)
              .where((r) => r.uuid == removed!.receiptUuid)
              .firstOrNull ??
          returnReceiptProviderSingle().receipts
              .where((r) => r.uuid == removed!.receiptUuid)
              .firstOrNull;
      if (receipt != null) {
        await deleteBookingReceipt(receipt);
      }
    }
    return BookingResult.ok(booking: bookingByUuid(bookingUuid) ?? updated);
  }

  Future<BookingResult> addExtraService({
    required String bookingUuid,
    required BookingRoomService service,
    bool payNow = false,
    List<PaymentEntry> entries = const [],
    PaymentMethod? selectedBank,
  }) async {
    final saved = await saveRoomService(bookingUuid, service);
    if (!saved.isOk || saved.booking == null) return saved;
    if (!payNow || entries.isEmpty) return saved;
    final paidResult = await addPayment(
      booking: saved.booking!,
      entries: entries,
      selectedBank: selectedBank,
      comment: 'Extra Service: ${service.note ?? ''}'.trim(),
    );
    if (paidResult.isOk && paidResult.receipt != null) {
      final linked = BookingRoomService(
        uuid: service.uuid,
        time: service.time,
        note: service.note,
        subStaffUuid: service.subStaffUuid,
        subStaffName: service.subStaffName,
        createdAt: service.createdAt,
        staffId: service.staffId,
        staffName: service.staffName,
        amount: service.amount,
        isExtra: true,
        receiptUuid: paidResult.receipt!.uuid,
      );
      await saveRoomService(bookingUuid, linked);
      return BookingResult.ok(
        booking: bookingByUuid(bookingUuid) ?? paidResult.booking,
        receipt: paidResult.receipt,
      );
    }
    return saved;
  }

  // Cancels the booking. With [refundAmount] above zero, also creates a
  // refund receipt paid back by one [refundMethod]; a refund to Account
  // credits the customer's account. Earlier payment receipts are kept.
  //
  // Order: the cancel (amount paid unchanged), then the refund receipt,
  // then the amount paid. If the app stops after the receipt, the
  // queued receipt lets the next sync's repairAmountPaid set the amount.
  Future<BookingResult> cancelWithRefund({
    required BookingRecord booking,
    String? reason,
    double refundAmount = 0,
    String refundMethod = PaymentMethods.cash,
    PaymentMethod? selectedBank,
  }) async {
    if (!booking.holdsRoom ||
        (!booking.isReserved && !booking.end.isAfter(DateTime.now()))) {
      return BookingResult.error('Only an active booking can be cancelled.');
    }
    final orderError = _newOrderPendingError(booking.uuid);
    if (orderError != null) return BookingResult.error(orderError);
    final refund = roundMoney(refundAmount);
    if (refund > 0) {
      final error = validateRefund(
        amount: refund,
        netPaid: booking.paid,
        method: refundMethod,
        accountAllowed: _accountAllowed() && booking.customerUuid != null,
      );
      if (error != null) return BookingResult.error(error);
    }
    TempMainReceipt? receipt;
    try {
      var updated = booking.copyWith(
        status: BookingStatus.cancelled,
        cancelledAt: DateTime.now(),
        cancelReason: reason,
      );
      if (await updateBooking(updated, sync: false) != 1) {
        return BookingResult.error(
          'The booking could not be cancelled. Please try again.',
        );
      }
      if (refund > 0) {
        receipt = await _createRefund(
          booking: updated,
          amount: refund,
          method: refundMethod,
          selectedBank: selectedBank,
          comment: reason,
        );
        if (receipt == null) {
          // Put the booking back as it was.
          await updateBooking(booking, sync: false);
          return BookingResult.error(
            'The refund could not be saved, so the booking was not cancelled. Please try again.',
          );
        }
        updated = updated.copyWith(
          amountPaid: roundMoney(updated.paid - refund),
        );
        await updateBooking(updated, sync: false);
        await returnReceiptProviderSingle().loadReceiptsOffline(shopId());
      }
      await _markLeftRoom(booking);
      syncData();
      return BookingResult.ok(booking: updated, receipt: receipt);
    } catch (e) {
      await mainLocalLog('Error Cancelling Booking: $e');
      return BookingResult.error(
        'The booking could not be cancelled. Please try again.',
      );
    }
  }

  // A refund receipt (type 5, negative amounts) for [amount] paid back
  // by one [method]. A refund to Account credits the customer's account
  // (reversed if the receipt is deleted). Null if it couldn't be saved.
  Future<TempMainReceipt?> _createRefund({
    required BookingRecord booking,
    required double amount,
    required String method,
    PaymentMethod? selectedBank,
    String? comment,
  }) async {
    final user = currentUser();
    final receipt = await _saveReceipt(
      buildBookingRefundReceipt(
        booking: booking,
        amount: amount,
        method: method,
        uuid: uuidGen(),
        createdAt: DateTime.now(),
        staffId: user.userId ?? AuthService().currentUser,
        staffName: _staffName(),
        selectedBank: selectedBank,
        comment: comment,
      ),
      booking,
    );
    if (receipt == null) return null;
    if (method == PaymentMethods.account) {
      await returnCustomerAccountReceiptsProvider().createCustomerAccountReceipts(
        customerAccountReceipt: CustomerAccountReceipts(
          receiptUuid: receipt.uuid,
          isBalance: true,
          isAdd: true,
          amount: amount,
          customerName: booking.customerName,
          customerUuid: booking.customerUuid,
        ),
      );
    }
    return receipt;
  }

  // Why the receipt page can't delete [receipt] (a payment whose delete
  // would leave refunds above payments), or null.
  String? deleteBlockedReason(TempMainReceipt receipt) {
    final bookingUuid = receipt.bookingUuid;
    if (bookingUuid == null) return null;
    return bookingReceiptDeleteError(
      receipt: receipt,
      receipts: receiptsForBooking(bookingUuid),
      booking: bookingByUuid(bookingUuid),
    );
  }

  // Receipt page Delete for a booking payment (type 4) or refund (5).
  // Deletes the receipt the way invoice payments are deleted (no stock
  // change; customer account entries reversed), then corrects the
  // booking's amount paid here and marks it to be re-checked against
  // the server after the next sync.
  Future<int> deleteBookingReceipt(TempMainReceipt receipt) async {
    if (deleteBlockedReason(receipt) != null) return 0;
    try {
      await returnReceiptProviderSingle()
          .deleteReceiptWithoutUpdatingInventory(receipt: receipt);
      final bookingUuid = receipt.bookingUuid;
      if (bookingUuid != null) {
        _serverReceipts[bookingUuid]?.removeWhere(
          (r) => r.uuid == receipt.uuid,
        );
        markForRepair(bookingUuid);
        final booking = bookingByUuid(bookingUuid);
        if (booking != null) {
          await updateBooking(
            booking.copyWith(
              amountPaid: paidAfterDeletingReceipt(booking, receipt),
            ),
            sync: false,
          );
        }
      }
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Deleting Booking Receipt: $e');
      return 0;
    }
  }

  // The overpayment Refund Overpayment can give back: the room's, less
  // what the booking's invoices still owe (0 when that leaves nothing).
  double refundableOverpayment(BookingRecord booking) => overpaidAmount(
    booking,
    invoicesOwed: bookingMoneyFor(booking).invoicesOwed,
  );

  // Booking Details: gives back what was paid above the booking amount
  // (after an edit lowered it). Any booking that isn't cancelled,
  // including checked-out ones. Up to the overpaid amount less what its
  // invoices still owe (refundableOverpayment), one method.
  Future<BookingResult> refundOverpayment({
    required BookingRecord booking,
    required double amount,
    required String method,
    PaymentMethod? selectedBank,
    String? comment,
  }) async {
    final invoicesOwed = bookingMoneyFor(booking).invoicesOwed;
    if (!canRefundOverpayment(booking, invoicesOwed: invoicesOwed)) {
      return BookingResult.error('This booking has no overpayment to refund.');
    }
    final refund = roundMoney(amount);
    final error = validateOverpaymentRefund(
      amount: refund,
      overpaid: overpaidAmount(booking, invoicesOwed: invoicesOwed),
      method: method,
      accountAllowed: _accountAllowed() && booking.customerUuid != null,
    );
    if (error != null) return BookingResult.error(error);
    try {
      final receipt = await _createRefund(
        booking: booking,
        amount: refund,
        method: method,
        selectedBank: selectedBank,
        comment: comment,
      );
      if (receipt == null) {
        return BookingResult.error(
          'The refund could not be saved. Please try again.',
        );
      }
      final updated = booking.copyWith(
        amountPaid: roundMoney(booking.paid - refund),
      );
      await updateBooking(updated, sync: false);
      await returnReceiptProviderSingle().loadReceiptsOffline(shopId());
      syncData();
      return BookingResult.ok(booking: updated, receipt: receipt);
    } catch (e) {
      await mainLocalLog('Error Refunding Booking Overpayment: $e');
      return BookingResult.error(
        'The refund could not be saved. Please try again.',
      );
    }
  }

  //
  // amountPaid repair. Receipts are the source of truth: two devices
  // taking payments offline each upload their own amountPaid, so after a
  // receipts sync (and when Booking Details opens online) the total is
  // recomputed from the server's receipts plus this device's queued
  // ones. The last device to sync therefore sees every payment.
  //

  // Bookings whose amountPaid must be re-checked although none of their
  // receipts is queued (e.g. a booking receipt deleted here).
  final Set<String> _repairQueue = {};

  void markForRepair(String bookingUuid) => _repairQueue.add(bookingUuid);

  // Called by syncData before the receipts are uploaded.
  Set<String> bookingsWithQueuedReceipts() {
    final uuids = <String>{..._repairQueue};
    // Booking payments and refunds only (sales made from a booking don't
    // change its amount paid).
    for (final created in CreatedReceiptsFunc().getReceipts()) {
      final bookingUuid = created.receipt.bookingUuid;
      if (bookingUuid != null && created.receipt.isBookingReceipt) {
        uuids.add(bookingUuid);
      }
    }
    final updatedUuids =
        UpdatedReceiptsFunc().getReceiptIds().map((u) => u.receiptUuid).toSet();
    if (updatedUuids.isNotEmpty) {
      for (final receipt in returnReceiptProviderSingle().receipts) {
        if (receipt.bookingUuid != null &&
            receipt.isBookingReceipt &&
            updatedUuids.contains(receipt.uuid)) {
          uuids.add(receipt.bookingUuid!);
        }
      }
    }
    return uuids;
  }

  // Recomputes amountPaid for [bookingUuids] from the server's receipts
  // and queues an update for any booking that differs (uploaded by the
  // same sync when called before the booking steps). Does nothing
  // offline or when the server can't be read. Returns how many changed.
  Future<int> repairAmountPaid(Iterable<String> bookingUuids) async {
    final wanted = bookingUuids.toSet();
    if (wanted.isEmpty || !_hotelOn()) return 0;
    try {
      if (!await connectivity.isOnline()) return 0;
      final server = <TempMainReceipt>[];
      final list = wanted.toList();
      const chunk = 100;
      // Paged, so a server row limit never cuts a booking's receipts
      // short; ordered by uuid so pages don't overlap.
      const pageSize = 1000;
      for (var i = 0; i < list.length; i += chunk) {
        final part = list.sublist(
          i,
          i + chunk > list.length ? list.length : i + chunk,
        );
        var from = 0;
        while (true) {
          final data = await supabase
              .from('receipts')
              .select()
              .eq('shop_id', shopId())
              .inFilter('booking_uuid', part)
              // Payments and refunds only, not sales made from the
              // booking.
              .inFilter('sale_type_index', [
                BookingReceiptType.payment,
                BookingReceiptType.refund,
              ])
              .order('uuid')
              .range(from, from + pageSize - 1);
          server.addAll(data.map((json) => TempMainReceipt.fromJson(json)));
          if (data.length < pageSize) break;
          from += pageSize;
        }
      }
      return await applyAmountPaidRepair(wanted, server);
    } catch (e) {
      await mainLocalLog('Error Repairing Booking Amount Paid: $e');
      return 0;
    }
  }

  // The part of repairAmountPaid after the server read: merges [server]
  // with this device's queued and pending-delete receipts and fixes
  // every booking in [wanted] whose amount paid differs. Returns how
  // many changed.
  @visibleForTesting
  Future<int> applyAmountPaidRepair(
    Set<String> wanted,
    List<TempMainReceipt> server,
  ) async {
    // Booking payments and refunds only (types 4 and 5): sales made from
    // a booking carry its uuid too, but aren't payments on it.
    server = server.where((r) => r.isBookingReceipt).toList();
    final localPending =
        CreatedReceiptsFunc()
            .getReceipts()
            .map((c) => c.receipt)
            .where((r) => wanted.contains(r.bookingUuid) && r.isBookingReceipt)
            .toList();
    final pendingDeletes =
        DeletedReceiptsFunc()
            .getReceiptIds()
            .map((d) => d.receiptUuid)
            .toSet();
    final merged = mergeBookingReceipts(
      server: server,
      localPending: localPending,
      pendingDeleteUuids: pendingDeletes,
    );
    for (final uuid in wanted) {
      _serverReceipts[uuid] =
          server.where((r) => r.bookingUuid == uuid).toList();
    }
    var changed = 0;
    for (final uuid in wanted) {
      final booking = bookingByUuid(uuid);
      if (booking == null) continue;
      final net = netPaidFromReceipts(
        merged.where((r) => r.bookingUuid == uuid),
      );
      if ((net - booking.paid).abs() > bookingMoneyTolerance) {
        await mainLocalLog(
          'Booking $uuid amount paid repaired: ${booking.paid} -> $net',
        );
        await updateBooking(booking.copyWith(amountPaid: net), sync: false);
        changed++;
      }
    }
    _repairQueue.removeAll(wanted);
    // The payments list reads _serverReceipts.
    notifyListeners();
    return changed;
  }

  // Booking Details: re-checks this booking's amount paid against the
  // server when online, and uploads a corrected total straight away.
  Future<void> refreshBookingPayments(String bookingUuid) async {
    final changed = await repairAmountPaid([bookingUuid]);
    if (changed > 0) syncData();
  }

  //
  // Sync (called from DataProvider.syncData)
  //

  Future<void> createBookingsSync() async {
    await _upsertQueue(
      items:
          CreatedBookingRecordsFunc()
              .getAll()
              .map((c) => c.booking)
              .toList(),
      onDone: (uuid) => CreatedBookingRecordsFunc().delete(uuid),
      label: 'Created',
      checkRemoteNewer: false,
    );
  }

  Future<void> updateBookingsSync() async {
    await _upsertQueue(
      items:
          UpdatedBookingRecordsFunc()
              .getAll()
              .map((u) => u.booking)
              .toList(),
      onDone: (uuid) => UpdatedBookingRecordsFunc().delete(uuid),
      label: 'Updated',
      checkRemoteNewer: true,
    );
  }

  Future<void> _upsertQueue({
    required List<BookingRecord> items,
    required Future<int> Function(String uuid) onDone,
    required String label,
    required bool checkRemoteNewer,
  }) async {
    try {
      if (items.isEmpty || !await connectivity.isOnline()) return;
      var count = 0;
      for (final booking in items) {
        try {
          if (checkRemoteNewer) {
            final remote =
                await supabase
                    .from(tableName)
                    .select('status, updated_at')
                    .eq('uuid', booking.uuid)
                    .maybeSingle();
            if (remote != null) {
              final remoteStatus = remote['status'] as int?;
              final remoteUpdatedRaw = remote['updated_at'] as String?;
              final remoteUpdatedAt =
                  remoteUpdatedRaw == null
                      ? null
                      : DateTime.tryParse(remoteUpdatedRaw)?.toUtc();
              final localUpdatedAt = (booking.updatedAt ?? booking.createdAt).toUtc();
              final serverAlreadyClosed =
                  (remoteStatus == BookingStatus.cancelled ||
                      remoteStatus == BookingStatus.checkedOut ||
                      remoteStatus == BookingStatus.noShow) &&
                  booking.holdsRoom;
              if (serverAlreadyClosed ||
                  (remoteUpdatedAt != null &&
                      localUpdatedAt.isBefore(remoteUpdatedAt))) {
                await mainLocalLog(
                  'Skipped $label Booking ${booking.uuid}, remote is newer or already closed',
                );
                await onDone(booking.uuid);
                continue;
              }
            }
          }
          // updated_at is stamped at upload, not at the local edit,
          // so a change made offline and uploaded later is still newer
          // than other devices' last pull.
          final payload =
              booking.toJson()
                ..['updated_at'] =
                    DateTime.now().toUtc().toIso8601String();
          await supabase
              .from(tableName)
              .upsert(payload, onConflict: 'uuid');
          await onDone(booking.uuid);
          count++;
        } on PostgrestException catch (e) {
          await mainLocalLog(
            'Error Syncing $label Booking ${booking.uuid}: $e',
          );
        }
      }
      await mainLocalLog('$count $label Bookings synced ✅');
    } catch (e) {
      await mainLocalLog('$label Bookings sync failed ❌: $e');
    }
  }

  Future<void> deleteBookingsSync() async {
    try {
      final deleted = DeletedBookingRecordsFunc().getAll();
      if (deleted.isEmpty || !await connectivity.isOnline()) return;
      final uuids = deleted.map((d) => d.bookingUuid).toList();
      await supabase.from(tableName).delete().inFilter('uuid', uuids);
      for (final uuid in uuids) {
        await DeletedBookingRecordsFunc().delete(uuid);
      }
      await mainLocalLog('${uuids.length} Bookings deleted ✅');
    } catch (e) {
      await mainLocalLog('Deleted Bookings sync failed ❌: $e');
    }
  }

  //
  // Loading
  //

  Future<List<BookingRecord>> getBookings() async {
    await getBookingsOffline();
    try {
      if (!_hotelOn() ||
          !BookingRecordsFunc().isSynced() ||
          !await connectivity.isOnline()) {
        return bookingsMain;
      }
      isLoading = true;
      notifyListeners();
      final fetched = <BookingRecord>[];
      const pageSize = 1000;
      var from = 0;
      while (true) {
        final data = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId())
            .order('booking_start', ascending: false)
            .range(from, from + pageSize - 1);
        fetched.addAll(
          data.map((json) => BookingRecord.fromJson(json)),
        );
        if (data.length < pageSize) break;
        from += pageSize;
      }
      if (BookingRecordsFunc().isSynced()) {
        await BookingRecordsFunc().insertAll(fetched);
        await getBookingsOffline();
        // Bookings deleted on another device are gone now.
        await discardOrphanBookingCarts();
      }
      await mainLocalLog('Bookings Gotten: ${fetched.length}');
    } catch (e) {
      await mainLocalLog('Error Getting Bookings: $e');
    } finally {
      isLoading = false;
      await getBookingsOffline();
    }
    return bookingsMain;
  }

  Future<List<BookingRecord>> getActiveBookings() async {
    await getBookingsOffline();
    try {
      if (!_hotelOn() ||
          !BookingRecordsFunc().isSynced() ||
          !await connectivity.isOnline()) {
        return bookingsMain;
      }
      isLoading = true;
      notifyListeners();
      final fetched = <BookingRecord>[];
      const pageSize = 1000;
      var from = 0;
      while (true) {
        final data = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId())
            .inFilter('status', [BookingStatus.active, BookingStatus.reserved])
            .order('booking_start', ascending: false)
            .range(from, from + pageSize - 1);
        fetched.addAll(
          data.map((json) => BookingRecord.fromJson(json)),
        );
        if (data.length < pageSize) break;
        from += pageSize;
      }
      if (BookingRecordsFunc().isSynced()) {
        await BookingRecordsFunc().replaceActiveBookings(shopId(), fetched);
        await getBookingsOffline();
      }
      await mainLocalLog('Active Bookings Gotten: ${fetched.length}');
    } catch (e) {
      await mainLocalLog('Error Getting Active Bookings: $e');
    } finally {
      isLoading = false;
      await getBookingsOffline();
    }
    return bookingsMain;
  }

  // Booking carts (New Order's and Order Service's) whose booking is no
  // longer on this device (deleted on another device) are discarded, so
  // their items stop counting in stock across carts. Returns how many
  // bookings' carts.
  @visibleForTesting
  Future<int> discardOrphanBookingCarts() async {
    final sales = returnSalesProvider();
    final kept = {for (final booking in bookingsMain) booking.uuid};
    final orphans = {
      for (final mainCart in sales.bookingMainCarts)
        if (mainCart.bookingUuid != null &&
            !kept.contains(mainCart.bookingUuid))
          mainCart.bookingUuid!,
    };
    for (final bookingUuid in orphans) {
      await sales.discardBookingCart(bookingUuid);
    }
    return orphans.length;
  }

  Future<List<BookingRecord>> getBookingsOffline() async {
    final current = shopId();
    bookingsMain =
        BookingRecordsFunc()
            .getAll()
            .where((b) => b.shopId == current)
            .toList();
    // Booking times decide when room tiles change status.
    RoomsProvider().scheduleStatusRefresh();
    notifyListeners();
    return bookingsMain;
  }
}
