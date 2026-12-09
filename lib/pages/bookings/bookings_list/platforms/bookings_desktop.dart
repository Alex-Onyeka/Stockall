import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/bookings_list/components/bookings_page_state.dart';
import 'package:stockall/pages/rooms/components/hotel_tab_shell.dart';

// As a Home tab: laid out like Items, Storage and Sales (side drawer,
// the page in a white card, right sidebar). See HotelTabShell.
class BookingsDesktop extends StatefulWidget {
  final bool isMainTab;
  final String? roomUuid;
  final String? customerUuid;
  final String? customerName;
  final String? attendantUuid;
  final String? attendantName;

  const BookingsDesktop({
    super.key,
    this.isMainTab = false,
    this.roomUuid,
    this.customerUuid,
    this.customerName,
    this.attendantUuid,
    this.attendantName,
  });

  @override
  State<BookingsDesktop> createState() => _BookingsDesktopState();
}

class _BookingsDesktopState extends State<BookingsDesktop>
    with BookingsPageState<BookingsDesktop> {
  @override
  bool get isMainTab => widget.isMainTab;

  @override
  String? get roomUuid => widget.roomUuid;

  @override
  String? get customerUuid => widget.customerUuid;

  @override
  String? get customerName => widget.customerName;

  @override
  String? get attendantUuid => widget.attendantUuid;

  @override
  String? get attendantName => widget.attendantName;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return HotelTabShell(
      isMainTab: isMainTab,
      child: Scaffold(
        appBar: appBar(
          context: context,
          title: pageTitle,
          // A tab has no back arrow: the drawer is beside it.
          turnOff: isMainTab,
          backAction: backAction,
          widget: refreshButton(),
        ),
        body: bookingsBody(theme),
        floatingActionButton: createBookingButton(theme),
      ),
    );
  }
}
