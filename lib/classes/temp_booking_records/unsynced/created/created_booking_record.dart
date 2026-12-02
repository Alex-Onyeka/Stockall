import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';

part 'created_booking_record.g.dart';

@HiveType(typeId: 181)
class CreatedBookingRecord extends HiveObject {
  @HiveField(0)
  BookingRecord booking;

  CreatedBookingRecord({required this.booking});
}
