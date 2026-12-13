import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/appointments/components/appointments_page_state.dart';

// Phones: a week of days across the top, then the list.
class AppointmentsMobile extends StatefulWidget {
  const AppointmentsMobile({super.key});

  @override
  State<AppointmentsMobile> createState() => _AppointmentsMobileState();
}

class _AppointmentsMobileState extends State<AppointmentsMobile>
    with AppointmentsPageState<AppointmentsMobile> {
  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Appointments',
        widget: refreshButton(),
      ),
      body: appointmentsBody(theme, showsCalendar: false),
    );
  }
}
