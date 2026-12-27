import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_history.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/pages/rooms/rooms_page.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Assigned Rooms, Assigned Bookings, and Room Service History for a
/// Sub-Staff with Room Attendant enabled (shown when Hotel is on).
class SubStaffHotelSections extends StatefulWidget {
  final TempSubStaff subStaff;

  const SubStaffHotelSections({
    super.key,
    required this.subStaff,
  });

  @override
  State<SubStaffHotelSections> createState() => _SubStaffHotelSectionsState();
}

class _SubStaffHotelSectionsState extends State<SubStaffHotelSections> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) returnRoomServiceRecordsProvider().getRecords();
    });
  }

  @override
  Widget build(BuildContext context) {
    final uuid = widget.subStaff.uuid;
    if (uuid == null || !returnShopProvider(context: context).isHotelOn()) {
      return const SizedBox.shrink();
    }
    final theme = returnTheme(context);
    final name = widget.subStaff.staffName ?? 'Sub Staff';

    final roomsProvider = returnRoomsProvider(context: context);
    final bookingsProvider = returnBookingRecordsProvider(context: context);
    final serviceRecordsProvider = returnRoomServiceRecordsProvider(
      context: context,
    );

    final assignedRooms =
        roomsProvider
            .rooms()
            .where((r) => r.getAttendantUuids().contains(uuid))
            .toList();

    final assignedBookings =
        bookingsProvider.bookings().where((b) {
          final room = roomsProvider.roomByUuid(b.roomUuid);
          final onRoom = room?.getAttendantUuids().contains(uuid) ?? false;
          final onService = b.getRoomServices().any(
            (s) => s.subStaffUuid == uuid,
          );
          return onRoom || onService;
        }).toList()
          ..sort((a, b) {
            final aActive = a.status == BookingStatus.active ? 0 : 1;
            final bActive = b.status == BookingStatus.active ? 0 : 1;
            if (aActive != bActive) return aActive.compareTo(bActive);
            return b.start.compareTo(a.start);
          });

    final services =
        roomServiceHistory(
          bookings: bookingsProvider.bookingsMain,
          records: serviceRecordsProvider.recordsMain,
        ).where((e) => e.service.subStaffUuid == uuid).toList();

    return Column(
      spacing: 12,
      children: [
        _sectionCard(
          theme: theme,
          icon: Icons.meeting_room_outlined,
          title: 'Assigned Rooms (${assignedRooms.length})',
          onViewAll:
              assignedRooms.isEmpty
                  ? null
                  : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => RoomsPage(
                            attendantUuid: uuid,
                            attendantName: name,
                          ),
                    ),
                  ),
          emptyText: 'No rooms assigned yet.',
          children: [
            for (final RoomClass room in assignedRooms.take(5))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  room.name,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RoomDetailsPage(roomUuid: room.uuid),
                      ),
                    ),
              ),
          ],
        ),
        _sectionCard(
          theme: theme,
          icon: Icons.event_note_outlined,
          title: 'Bookings (${assignedBookings.length})',
          onViewAll:
              assignedBookings.isEmpty
                  ? null
                  : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => BookingsPage(
                            attendantUuid: uuid,
                            attendantName: name,
                          ),
                    ),
                  ),
          emptyText: 'No bookings recorded yet.',
          children: [
            for (final BookingRecord booking in assignedBookings.take(5))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${booking.roomName} · ${bookingCustomerText(booking)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  formatDateWithTime(booking.start),
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) =>
                                BookingDetailsPage(bookingUuid: booking.uuid),
                      ),
                    ),
              ),
          ],
        ),
        _sectionCard(
          theme: theme,
          icon: Icons.cleaning_services_outlined,
          title: 'Room Services (${services.length})',
          emptyText: 'No room service records yet.',
          children: [
            for (final item in services.take(8))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  item.service.note?.trim().isNotEmpty == true
                      ? item.service.note!.trim()
                      : 'Room Service',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${item.roomName ?? 'Room'} · ${formatDateWithTime(item.service.time)}',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _sectionCard({
    required ThemeProvider theme,
    required IconData icon,
    required String title,
    required String emptyText,
    required List<Widget> children,
    VoidCallback? onViewAll,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(color: Color.fromARGB(26, 0, 0, 0), blurRadius: 10),
        ],
        color: Colors.white,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: 6,
                children: [
                  Icon(icon, size: 16, color: theme.lightModeColor.prColor300),
                  Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (onViewAll != null)
                TextButton(
                  onPressed: onViewAll,
                  child: Text(
                    'View All',
                    style: TextStyle(fontSize: theme.mobileTexts.b4.fontSize),
                  ),
                ),
            ],
          ),
          Divider(color: Colors.grey.shade200, height: 16),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                emptyText,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
            )
          else
            Material(
              type: MaterialType.transparency,
              child: Column(children: children),
            ),
        ],
      ),
    );
  }
}
