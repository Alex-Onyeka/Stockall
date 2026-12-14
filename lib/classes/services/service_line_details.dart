import 'package:stockall/classes/services/service_constants.dart';

// The optional appointment time and staff member of a service line.
// Cart, order, receipt, invoice and draft lines all save these five
// fields. A line without a time is a walk-in; a line without staff
// is Unassigned.
mixin ServiceLineDetails {
  String? get serviceUuid;

  DateTime? get scheduledStart;
  set scheduledStart(DateTime? value);

  DateTime? get scheduledEnd;
  set scheduledEnd(DateTime? value);

  // ServiceStaffType.value: 'real_user' or 'sub_staff'.
  String? get assignedStaffType;
  set assignedStaffType(String? value);

  String? get assignedStaffId;
  set assignedStaffId(String? value);

  // Saved with the id so old documents still read right after the
  // staff record is deleted.
  String? get assignedStaffName;
  set assignedStaffName(String? value);

  // What became of the money when the service was called off
  // (ServiceSettlement). Sale, cart and draft lines save it; an
  // order's lines are paid for as they are delivered, so they don't.
  Map<String, dynamic>? get serviceSettlement => null;
  set serviceSettlement(Map<String, dynamic>? value) {}

  // [assignedStaffName] as it is shown and printed.
  String? get staffDisplayName => cleanServiceStaffName(assignedStaffName);

  bool get isAppointment =>
      serviceUuid != null && scheduledStart != null;

  ServiceStaffAssignment? get assignedStaff {
    final id = assignedStaffId;
    if (id == null || id.isEmpty) return null;
    return ServiceStaffType.fromString(assignedStaffType) ==
            ServiceStaffType.subStaff
        ? ServiceStaffAssignment.subStaff(
          subStaffUuid: id,
          staffName: staffDisplayName,
        )
        : ServiceStaffAssignment.realUser(
          userId: id,
          staffName: staffDisplayName,
        );
  }

  // Null clears the staff member (Unassigned).
  set assignedStaff(ServiceStaffAssignment? staff) {
    assignedStaffType = staff?.staffType.value;
    assignedStaffId = staff?.effectiveId;
    assignedStaffName = cleanServiceStaffName(staff?.staffName);
  }

  // Replaces all these fields with [other]'s, empty ones included
  // (copyWith keeps the old value when given null).
  void setServiceDetailsFrom(ServiceLineDetails other) {
    scheduledStart = other.scheduledStart;
    scheduledEnd = other.scheduledEnd;
    assignedStaffType = other.assignedStaffType;
    assignedStaffId = other.assignedStaffId;
    assignedStaffName = other.assignedStaffName;
    serviceSettlement = other.serviceSettlement;
  }

  // A settled line is never joined with another.
  bool hasSameServiceDetails(ServiceLineDetails other) {
    return serviceSettlement == null &&
        other.serviceSettlement == null &&
        _sameMoment(scheduledStart, other.scheduledStart) &&
        _sameMoment(scheduledEnd, other.scheduledEnd) &&
        assignedStaffId == other.assignedStaffId;
  }

  // Times go out in UTC: the other dates in a line's JSON have no
  // time zone, which would move an appointment on another device.
  Map<String, dynamic> serviceDetailsToJson() => {
    if (scheduledStart != null)
      'scheduled_start':
          scheduledStart!.toUtc().toIso8601String(),
    if (scheduledEnd != null)
      'scheduled_end':
          scheduledEnd!.toUtc().toIso8601String(),
    if (assignedStaffType != null)
      'assigned_staff_type': assignedStaffType,
    if (assignedStaffId != null)
      'assigned_staff_id': assignedStaffId,
    if (assignedStaffName != null)
      'assigned_staff_name': assignedStaffName,
    if (serviceSettlement != null)
      'service_settlement': serviceSettlement,
  };
}

bool _sameMoment(DateTime? a, DateTime? b) =>
    a == null || b == null
        ? a == b
        : a.isAtSameMomentAs(b);

Map<String, dynamic>? settlementFromJson(dynamic raw) =>
    raw is Map ? raw.cast<String, dynamic>() : null;

// A time saved by serviceDetailsToJson, as local time.
DateTime? serviceTimeFromJson(dynamic raw) {
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString())?.toLocal();
}

// The appointment_from and appointment_to columns of a document with
// these [lines]: its earliest and latest appointment, so upcoming
// appointments can be found by date. Both are sent (null when no line
// has a time) whenever the document has a service, so clearing a time
// also clears the columns. Documents without services send neither.
Map<String, dynamic> appointmentDatesJson(
  Iterable<ServiceLineDetails> lines,
) {
  if (!lines.any((line) => line.serviceUuid != null)) {
    return const {};
  }
  final starts =
      lines
          .where((line) => line.isAppointment)
          .map((line) => line.scheduledStart!.toUtc())
          .toList()
        ..sort();
  return {
    'appointment_from':
        starts.isEmpty ? null : starts.first.toIso8601String(),
    'appointment_to':
        starts.isEmpty ? null : starts.last.toIso8601String(),
  };
}
