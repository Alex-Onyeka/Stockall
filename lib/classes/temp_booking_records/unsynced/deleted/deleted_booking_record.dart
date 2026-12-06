import 'package:hive/hive.dart';

part 'deleted_booking_record.g.dart';

@HiveType(typeId: 183)
class DeletedBookingRecord extends HiveObject {
  @HiveField(0)
  final String bookingUuid;

  @HiveField(1)
  final int shopId;

  DeletedBookingRecord({
    required this.bookingUuid,
    required this.shopId,
  });
}
