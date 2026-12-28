import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_room_reports/room_report.dart';

void main() {
  group('RoomReport model', () {
    test('round-trips JSON with booking and customer info', () {
      final reportTime = DateTime(2026, 12, 28, 10, 15);
      final report = RoomReport(
        uuid: '12345678-aaaa-bbbb-cccc-1234567890ab',
        shopId: 10,
        roomUuid: 'room-101',
        roomName: 'Deluxe 101',
        title: 'Broken bathroom window',
        message: 'Glass cracked near the latch during guest stay.',
        reportTime: reportTime,
        bookingUuid: 'bk-99',
        customerUuid: 'cust-7',
        customerName: 'Ada Obi',
        customerPhone: '08012345678',
        staffId: 'staff-1',
        staffName: 'Tunde Frontdesk',
        departmentUuid: 'dept-hotel',
        departmentName: 'Hotel',
        createdAt: reportTime,
      );

      expect(report.shortRef, '123456');
      expect(report.hasBooking, true);

      final decoded = RoomReport.fromJson(report.toJson());
      expect(decoded.uuid, report.uuid);
      expect(decoded.roomUuid, 'room-101');
      expect(decoded.roomName, 'Deluxe 101');
      expect(decoded.title, 'Broken bathroom window');
      expect(decoded.message, report.message);
      expect(decoded.bookingUuid, 'bk-99');
      expect(decoded.customerName, 'Ada Obi');
      expect(decoded.customerPhone, '08012345678');
      expect(decoded.staffName, 'Tunde Frontdesk');
    });

    test('supports standalone room report without booking or customer', () {
      final now = DateTime(2026, 12, 28, 11, 0);
      final report = RoomReport(
        uuid: 'abcdef00-1111-2222-3333-444455556666',
        shopId: 10,
        roomUuid: 'room-202',
        roomName: 'Suite 202',
        title: 'AC leaking water',
        message: 'Found water puddle under AC unit during inspection.',
        reportTime: now,
        createdAt: now,
      );

      expect(report.hasBooking, false);
      final decoded = RoomReport.fromJson(report.toJson());
      expect(decoded.bookingUuid, isNull);
      expect(decoded.customerUuid, isNull);
      expect(decoded.customerName, isNull);
      expect(decoded.hasBooking, false);
    });
  });
}
