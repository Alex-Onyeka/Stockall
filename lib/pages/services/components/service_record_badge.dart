import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';

/// The label and colour of a booking's state, the same wherever it shows.
({String label, Color color}) serviceRecordBadge(
  ServiceRecord record, {
  DateTime? now,
}) {
  if (isServiceRecordReadyForPickup(record)) {
    return (label: 'Ready for Pickup', color: Colors.teal.shade700);
  }
  if (isServiceRecordOverduePickup(record, now: now)) {
    return (label: 'Overdue', color: Colors.red.shade700);
  }
  final color =
      isServiceRecordRunningOver(record, now: now)
          ? Colors.orange.shade800
          : serviceStateColor(serviceRecordStateOf(record, now: now));
  return (label: serviceRecordStateLabel(record, now: now), color: color);
}

Color serviceStateColor(ServiceRecordState state) => switch (state) {
  ServiceRecordState.active => Colors.green.shade700,
  ServiceRecordState.upcoming => Colors.blue.shade700,
  ServiceRecordState.ended => Colors.grey.shade700,
  ServiceRecordState.cancelled => Colors.red.shade700,
  ServiceRecordState.noShow => Colors.brown.shade600,
};
