import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/appointments/platforms/appointments_desktop.dart';
import 'package:stockall/pages/appointments/platforms/appointments_mobile.dart';

// The side menu's index of the Appointments page.
const int appointmentsNavIndex = 16;

// Services booked for a time, from the orders, invoices and receipts
// they are on. Opened from the side menu ([fromMenu]), which stays
// beside it on desktop, or from the Services views of Sales and
// Invoices.
class AppointmentsPage extends StatefulWidget {
  final bool fromMenu;

  const AppointmentsPage({super.key, this.fromMenu = false});

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage> {
  @override
  void initState() {
    super.initState();
    if (!widget.fromMenu) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnNavProvider(context, listen: false).navigate(appointmentsNavIndex);
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: LayoutBuilder(
        builder:
            (context, constraints) =>
                constraints.maxWidth < mobileScreen
                    ? const AppointmentsMobile()
                    : AppointmentsDesktop(fromMenu: widget.fromMenu),
      ),
    );
  }
}
