import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_customer_account_receipts/customer_account_receipts.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/constants/calculations.dart';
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

  // Bookings visible in the current department.
  List<BookingRecord> bookings() {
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
  // deleted. Each receipt once.
  List<TempMainReceipt> receiptsForBooking(String bookingUuid) {
    final local =
        returnReceiptProviderSingle().receipts
            .where((r) => r.bookingUuid == bookingUuid)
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

  Future<TempMainReceipt?> _saveReceipt(
    TempMainReceipt receipt,
    BookingRecord booking,
  ) async {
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
            staffId: AuthService().currentUser ?? user.userId,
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
          staffId: AuthService().currentUser ?? user.userId,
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
  // Amount paid and status come from the stored booking, not the form's
  // copy: a payment, refund or cancel may have been saved since the
  // form opened.
  Future<BookingResult> editBooking(BookingRecord edited) async {
    final previous = bookingByUuid(edited.uuid);
    if (previous == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    if (!previous.holdsRoom) {
      return BookingResult.error(
        'Only an active booking can be changed.',
      );
    }
    edited = edited.copyWith(
      amountPaid: previous.paid,
      status: previous.status,
    );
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
    return BookingResult.ok(booking: edited);
  }

  // Ends the booking now (never later than the booked end) and frees the
  // room. When money is still owed, the amount is worked out again for
  // the time stayed, never below what was paid (checkOutFor). Works on
  // the stored booking, so a payment or cancel saved since the page
  // opened is kept.
  Future<BookingResult> checkOut(BookingRecord shown) async {
    final booking = bookingByUuid(shown.uuid);
    if (booking == null) {
      return BookingResult.error('This booking no longer exists.');
    }
    final now = DateTime.now();
    if (!canCheckOut(booking, now)) {
      return BookingResult.error(
        booking.holdsRoom
            ? 'This booking hasn\'t started yet, so it can\'t be checked out.'
            : 'Only an active booking can be checked out.',
      );
    }
    final out = checkOutFor(booking, now);
    final updated = booking.copyWith(
      status: BookingStatus.checkedOut,
      end: out.end,
      amount: out.amount,
      billedHours: out.billedHours,
      subtotal: out.subtotal,
    );
    if (await updateBooking(updated) != 1) {
      return BookingResult.error(
        'The booking could not be checked out. Please try again.',
      );
    }
    return BookingResult.ok(booking: updated);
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
    if (!booking.holdsRoom) {
      return BookingResult.error('Only an active booking can be cancelled.');
    }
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
        staffId: AuthService().currentUser ?? user.userId,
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

  // Booking Details: gives back what was paid above the booking amount
  // (after an edit lowered it). Any booking that isn't cancelled,
  // including checked-out ones. Up to the overpaid amount, one method.
  Future<BookingResult> refundOverpayment({
    required BookingRecord booking,
    required double amount,
    required String method,
    PaymentMethod? selectedBank,
    String? comment,
  }) async {
    if (!canRefundOverpayment(booking)) {
      return BookingResult.error('This booking has no overpayment to refund.');
    }
    final refund = roundMoney(amount);
    final error = validateOverpaymentRefund(
      amount: refund,
      overpaid: overpaidAmount(booking),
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
    for (final created in CreatedReceiptsFunc().getReceipts()) {
      final bookingUuid = created.receipt.bookingUuid;
      if (bookingUuid != null) uuids.add(bookingUuid);
    }
    final updatedUuids =
        UpdatedReceiptsFunc().getReceiptIds().map((u) => u.receiptUuid).toSet();
    if (updatedUuids.isNotEmpty) {
      for (final receipt in returnReceiptProviderSingle().receipts) {
        if (receipt.bookingUuid != null &&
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
    final localPending =
        CreatedReceiptsFunc()
            .getReceipts()
            .map((c) => c.receipt)
            .where((r) => wanted.contains(r.bookingUuid))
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
    );
  }

  Future<void> _upsertQueue({
    required List<BookingRecord> items,
    required Future<int> Function(String uuid) onDone,
    required String label,
  }) async {
    try {
      if (items.isEmpty || !await connectivity.isOnline()) return;
      var count = 0;
      for (final booking in items) {
        try {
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
