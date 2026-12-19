import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/providers/theme_provider.dart';

// Small rounded labels for a booking's state and payment status.
class BookingChip extends StatelessWidget {
  final String label;
  final Color fill;
  final Color border;
  final Color text;
  final ThemeProvider theme;

  const BookingChip({
    super.key,
    required this.label,
    required this.fill,
    required this.border,
    required this.text,
    required this.theme,
  });

  // Active green (like Booked rooms), upcoming blue, ended / checked out
  // grey, cancelled red.
  factory BookingChip.state(BookingState state, ThemeProvider theme) {
    switch (state) {
      case BookingState.reserved:
        return BookingChip(
          label: state.label,
          fill: Colors.indigo.shade50,
          border: Colors.indigo.shade300,
          text: Colors.indigo.shade800,
          theme: theme,
        );
      case BookingState.active:
        return BookingChip(
          label: state.label,
          fill: Colors.green.shade600,
          border: Colors.green.shade600,
          text: Colors.white,
          theme: theme,
        );
      case BookingState.upcoming:
        return BookingChip(
          label: state.label,
          fill: Colors.blue.shade50,
          border: Colors.blue.shade400,
          text: Colors.blue.shade900,
          theme: theme,
        );
      case BookingState.ended:
        return BookingChip(
          label: state.label,
          fill: Colors.orange.shade50,
          border: Colors.orange.shade400,
          text: Colors.orange.shade900,
          theme: theme,
        );
      case BookingState.awaitingCheckIn:
        return BookingChip(
          label: state.label,
          fill: Colors.amber.shade50,
          border: Colors.amber.shade700,
          text: Colors.brown.shade800,
          theme: theme,
        );
      case BookingState.checkedOut:
      case BookingState.noShow:
      case BookingState.notCheckedIn:
        return BookingChip(
          label: state.label,
          fill: Colors.grey.shade200,
          border: Colors.grey.shade500,
          text: Colors.grey.shade800,
          theme: theme,
        );
      case BookingState.cancelled:
        return BookingChip(
          label: state.label,
          fill: Colors.red.shade50,
          border: Colors.red.shade300,
          text: Colors.red.shade800,
          theme: theme,
        );
    }
  }

  factory BookingChip.payment(
    BookingPaymentStatus status,
    ThemeProvider theme,
  ) {
    final (Color fill, Color border, Color text) = switch (status) {
      BookingPaymentStatus.paid => (
        Colors.white,
        Colors.green.shade600,
        Colors.green.shade800,
      ),
      BookingPaymentStatus.part => (
        Colors.white,
        Colors.orange.shade400,
        Colors.orange.shade900,
      ),
      BookingPaymentStatus.unpaid => (
        Colors.white,
        Colors.red.shade300,
        Colors.red.shade800,
      ),
      BookingPaymentStatus.overpaid => (
        Colors.white,
        Colors.purple.shade300,
        Colors.purple.shade800,
      ),
    };
    return BookingChip(
      label: bookingPaymentStatusLabel(status),
      fill: fill,
      border: border,
      text: text,
      theme: theme,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          fontWeight: FontWeight.bold,
          color: text,
        ),
      ),
    );
  }
}
