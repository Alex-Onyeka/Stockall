import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/bookings_list/components/bookings_page_state.dart';

class BookingsMobile extends StatefulWidget {
  final bool isMainTab;
  final String? roomUuid;
  final String? customerUuid;
  final String? customerName;
  final String? attendantUuid;
  final String? attendantName;

  const BookingsMobile({
    super.key,
    this.isMainTab = false,
    this.roomUuid,
    this.customerUuid,
    this.customerName,
    this.attendantUuid,
    this.attendantName,
  });

  @override
  State<BookingsMobile> createState() => _BookingsMobileState();
}

class _BookingsMobileState extends State<BookingsMobile>
    with BookingsPageState<BookingsMobile> {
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
    return Scaffold(
      appBar: appBar(
        context: context,
        title: pageTitle,
        backAction: backAction,
        widget: refreshButton(),
      ),
      body: bookingsBody(theme),
      floatingActionButton: createBookingButton(theme),
    );
  }
}
