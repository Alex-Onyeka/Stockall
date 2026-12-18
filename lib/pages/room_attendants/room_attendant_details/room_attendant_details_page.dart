import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_history.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/desktop_page_container.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_details_section_widget.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/room_attendants/components/room_attendant_form_dialog.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/pages/rooms/rooms_page.dart';
import 'package:stockall/providers/theme_provider.dart';

class RoomAttendantDetailsPage extends StatefulWidget {
  final String attendantUuid;

  const RoomAttendantDetailsPage({
    super.key,
    required this.attendantUuid,
  });

  @override
  State<RoomAttendantDetailsPage> createState() =>
      _RoomAttendantDetailsPageState();
}

class _RoomAttendantDetailsPageState extends State<RoomAttendantDetailsPage> {
  bool isBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) returnRoomServiceRecordsProvider().getRecords();
    });
  }

  Future<void> _editAttendant(RoomAttendantClass attendant) async {
    await showRoomAttendantFormDialog(context: context, attendant: attendant);
  }

  void _deleteAttendant(ThemeProvider theme, RoomAttendantClass attendant) {
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Delete Room Attendant?',
          message:
              'Are you sure you want to delete ${attendant.name}? This action cannot be undone.',
          action: () async {
            Navigator.of(confirmContext).pop();
            setState(() => isBusy = true);
            final res = await returnRoomAttendantsProvider().deleteAttendant(
              attendant,
            );
            if (!mounted) return;
            setState(() => isBusy = false);
            if (res == 1) {
              Navigator.of(context).pop();
            }
          },
        );
      },
    );
  }

  List<RoomClass> _assignedRooms(String attendantUuid) {
    return returnRoomsProvider(context: context)
        .rooms()
        .where((r) => r.getAttendantUuids().contains(attendantUuid))
        .toList();
  }

  List<BookingRecord> _assignedBookings(String attendantUuid) {
    final roomsProvider = returnRoomsProvider(context: context);
    final list =
        returnBookingRecordsProvider(context: context).bookings().where((b) {
          final room = roomsProvider.roomByUuid(b.roomUuid);
          final onRoom =
              room?.getAttendantUuids().contains(attendantUuid) ?? false;
          final onService = b.getRoomServices().any(
            (s) => s.subStaffUuid == attendantUuid,
          );
          return onRoom || onService;
        }).toList();

    list.sort((a, b) {
      final aActive = a.status == BookingStatus.active ? 0 : 1;
      final bActive = b.status == BookingStatus.active ? 0 : 1;
      if (aActive != bActive) return aActive.compareTo(bActive);
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  // Room services the attendant did, newest first: on bookings and on
  // rooms with nobody in them.
  List<RoomServiceEntry> _roomServices(String attendantUuid) {
    returnBookingRecordsProvider(context: context);
    return returnRoomServiceRecordsProvider(context: context)
        .history()
        .where((e) => e.service.subStaffUuid == attendantUuid)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final attendant = returnRoomAttendantsProvider(
      context: context,
    ).attendantByUuid(widget.attendantUuid);

    if (attendant == null) {
      return Scaffold(
        appBar: appBar(
          context: context,
          title: 'Room Attendant',
          backAction: () => Navigator.of(context).pop(),
        ),
        body: Center(
          child: Text(
            'Room attendant not found.',
            style: TextStyle(fontSize: theme.mobileTexts.b2.fontSize),
          ),
        ),
      );
    }

    final rooms = _assignedRooms(attendant.uuid);
    final bookings = _assignedBookings(attendant.uuid);
    final services = _roomServices(attendant.uuid);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= tabletScreenSmall;
        final content = SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 25 : 15,
            10,
            isDesktop ? 25 : 15,
            30,
          ),
          child: Column(
            spacing: 15,
            children: [
              _detailsCard(theme, attendant),
              if (isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 15,
                  children: [
                    Expanded(
                      child: _assignedRoomsCard(theme, attendant, rooms),
                    ),
                    Expanded(
                      child: _assignedBookingsCard(theme, attendant, bookings),
                    ),
                  ],
                )
              else ...[
                _assignedRoomsCard(theme, attendant, rooms),
                _assignedBookingsCard(theme, attendant, bookings),
              ],
              _roomServicesCard(theme, services),
            ],
          ),
        );

        final scaffold = Scaffold(
          appBar: appBar(
            context: context,
            title: attendant.name,
            backAction: () => Navigator.of(context).pop(),
          ),
          body: content,
        );

        if (!isDesktop) return scaffold;
        return Scaffold(
          backgroundColor: Colors.grey.shade100,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: DesktopPageContainer(widget: scaffold),
            ),
          ),
        );
      },
    );
  }

  Widget _detailsCard(ThemeProvider theme, RoomAttendantClass attendant) {
    String orNotSet(String? v) =>
        (v == null || v.trim().isEmpty) ? 'Not Set' : v.trim();

    Widget field(String title, String text) => Expanded(
      child: CustomerDetailsColumnSection(
        theme: theme,
        title: title,
        text: text,
      ),
    );

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(color: Color.fromARGB(26, 0, 0, 0), blurRadius: 10),
        ],
        color: Colors.white,
      ),
      child: Column(
        children: [
          Row(
            spacing: 5,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey.shade100,
                ),
                child: const Icon(size: 16, Icons.badge_outlined),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'ATTENDANT DETAILS',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (authorization(
                authorized: Authorizations().updateRoomAttendants,
              ))
                ActionButtonSmall(
                  isLoading: isBusy,
                  action: isBusy ? null : () => _editAttendant(attendant),
                  text: 'Edit',
                  textColor: Colors.grey.shade600,
                  icon: Icon(size: 16, color: Colors.grey.shade600, Icons.edit),
                ),
              if (authorization(
                authorized: Authorizations().deleteRoomAttendants,
              ))
                ActionButtonSmall(
                  isLoading: isBusy,
                  action:
                      isBusy ? null : () => _deleteAttendant(theme, attendant),
                  text: 'Delete',
                  textColor: Colors.red.shade400,
                  icon: Icon(
                    size: 16,
                    color: Colors.red.shade400,
                    Icons.delete_outline_rounded,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              field('Name', attendant.name),
              field('Phone Number', orNotSet(attendant.phone)),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              field('Email', orNotSet(attendant.email)),
              field('Department', orNotSet(attendant.departmentName)),
            ],
          ),
          if (attendant.createdAt != null) ...[
            const SizedBox(height: 15),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                field('Date Added', formatDateTime(attendant.createdAt!)),
                const Expanded(child: SizedBox()),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _assignedRoomsCard(
    ThemeProvider theme,
    RoomAttendantClass attendant,
    List<RoomClass> rooms,
  ) {
    final preview = rooms.take(5).toList();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 15),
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
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey.shade100,
                ),
                child: const Icon(size: 16, Icons.hotel_outlined),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ASSIGNED ROOMS (${rooms.length})',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (rooms.isNotEmpty &&
                  authorization(authorized: Authorizations().viewRooms))
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => RoomsPage(
                              attendantUuid: attendant.uuid,
                              attendantName: attendant.name,
                            ),
                      ),
                    );
                  },
                  child: Text(
                    'See All',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (preview.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: Text(
                'No rooms assigned to this attendant yet.',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < preview.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: Colors.grey.shade200),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    mouseCursor: SystemMouseCursors.click,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.grey.shade100,
                      child: const Icon(Icons.meeting_room_outlined, size: 17),
                    ),
                    title: Text(
                      preview[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: Colors.grey.shade400,
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => RoomDetailsPage(roomUuid: preview[i].uuid),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _assignedBookingsCard(
    ThemeProvider theme,
    RoomAttendantClass attendant,
    List<BookingRecord> bookings,
  ) {
    final preview = bookings.take(5).toList();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 15),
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
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey.shade100,
                ),
                child: const Icon(size: 16, Icons.book_online_outlined),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ASSIGNED BOOKINGS (${bookings.length})',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (bookings.isNotEmpty &&
                  authorization(authorized: Authorizations().viewBookings))
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => BookingsPage(
                              attendantUuid: attendant.uuid,
                              attendantName: attendant.name,
                            ),
                      ),
                    );
                  },
                  child: Text(
                    'See All',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (preview.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: Text(
                'No bookings associated with this attendant yet.',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < preview.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: Colors.grey.shade200),
                  _bookingPreviewTile(theme, preview[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }

  // The latest five; the count is all of them.
  Widget _roomServicesCard(
    ThemeProvider theme,
    List<RoomServiceEntry> services,
  ) {
    final preview = services.take(5).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 15),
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
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey.shade100,
                ),
                child: const Icon(size: 16, Icons.cleaning_services_outlined),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ROOM SERVICES (${services.length})',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (preview.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: Text(
                'No room services by this attendant yet.',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
            )
          else
            for (var i = 0; i < preview.length; i++) ...[
              if (i > 0) Divider(height: 1, color: Colors.grey.shade200),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  preview[i].service.note ?? 'Room service',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b2.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${preview[i].roomName ?? 'Room'}  |  ${formatDateWithTime(preview[i].service.time)}  |  ${preview[i].guestText}',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }

  Widget _bookingPreviewTile(ThemeProvider theme, BookingRecord b) {
    final isActive = b.status == BookingStatus.active;
    final statusText =
        b.status == BookingStatus.active
            ? 'Active'
            : b.status == BookingStatus.cancelled
            ? 'Cancelled'
            : 'Checked Out';
    final statusColor =
        isActive
            ? Colors.green.shade700
            : b.status == BookingStatus.cancelled
            ? Colors.red.shade600
            : Colors.grey.shade600;

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      mouseCursor: SystemMouseCursors.click,
      title: Text(
        '${b.roomName} · ${bookingCustomerText(b)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${formatDateWithTime(b.start)} - ${formatDateWithTime(b.end)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          color: Colors.grey.shade600,
        ),
      ),
      trailing: Text(
        statusText,
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          fontWeight: FontWeight.bold,
          color: statusColor,
        ),
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BookingDetailsPage(bookingUuid: b.uuid),
          ),
        );
      },
    );
  }
}
