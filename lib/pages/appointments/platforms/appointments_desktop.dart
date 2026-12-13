import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/appointments/components/appointments_page_state.dart';
import 'package:stockall/pages/rooms/components/hotel_tab_shell.dart';

// Desktop: a month calendar beside the list, or the phones' week of
// days when the card is too narrow for both. HotelTabShell is the
// frame, as on Room Bookings.
class AppointmentsDesktop extends StatefulWidget {
  final bool fromMenu;

  const AppointmentsDesktop({super.key, required this.fromMenu});

  @override
  State<AppointmentsDesktop> createState() => _AppointmentsDesktopState();
}

class _AppointmentsDesktopState extends State<AppointmentsDesktop>
    with AppointmentsPageState<AppointmentsDesktop> {
  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return HotelTabShell(
      isMainTab: widget.fromMenu,
      child: Scaffold(
        appBar: appBar(
          context: context,
          title: 'Appointments',
          // From the menu there is no back arrow: the menu is beside it.
          turnOff: widget.fromMenu,
          widget: refreshButton(),
        ),
        body: LayoutBuilder(
          builder:
              (context, constraints) => appointmentsBody(
                theme,
                showsCalendar: constraints.maxWidth >= 720,
              ),
        ),
      ),
    );
  }
}
