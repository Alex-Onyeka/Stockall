import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';

part 'updated_booking_record.g.dart';

@HiveType(typeId: 182)
class UpdatedBookingRecord extends HiveObject {
  @HiveField(0)
  BookingRecord booking;

  UpdatedBookingRecord({required this.booking});
}
