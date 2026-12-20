import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_history.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/components/room_service_dialog.dart';
import 'package:stockall/providers/theme_provider.dart';

Future<void> showRoomServicesHistoryDialog({
  required BuildContext context,
  required RoomClass room,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _RoomServicesHistoryDialog(room: room),
  );
}

class _RoomServicesHistoryDialog extends StatefulWidget {
  final RoomClass room;

  const _RoomServicesHistoryDialog({required this.room});

  @override
  State<_RoomServicesHistoryDialog> createState() =>
      _RoomServicesHistoryDialogState();
}

class _RoomServicesHistoryDialogState
    extends State<_RoomServicesHistoryDialog> {
  BookingDays? _pickedDays;
  bool _isLoading = false;
  bool _isBusy = false;

  BookingDays get _effectiveDays =>
      _pickedDays ?? BookingDays.single(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRange(_effectiveDays);
    });
  }

  Future<void> _loadRange(BookingDays days) async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    await returnRoomServiceRecordsProvider().getRecordsForRoomInRange(
      roomUuid: widget.room.uuid,
      start: days.start,
      end: days.end,
    );
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _openDatePicker(ThemeProvider theme) {
    if (_pickedDays != null) {
      setState(() => _pickedDays = null);
      _loadRange(_effectiveDays);
      return;
    }
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        final days = BookingDays.single(date);
        setState(() => _pickedDays = days);
        _loadRange(days);
      },
      rangeDate: (first, last) {
        if (first == null || !mounted) return;
        final days = BookingDays.range(first, last ?? DateTime.now());
        setState(() => _pickedDays = days);
        _loadRange(days);
      },
    );
  }

  String _daysLabel(BookingDays days) {
    final now = DateTime.now();
    if (days.isToday(now)) return 'Today';
    if (days.isSingleDay) return formatDateTime(days.start);
    return '${formatDateTime(days.start)} - ${formatDateTime(days.lastDay)}';
  }

  Future<void> _saveService(
    ThemeProvider theme, {
    RoomServiceEntry? editing,
  }) async {
    final service = await showRoomServiceDialog(
      context: context,
      roomUuid: widget.room.uuid,
      roomName: widget.room.name,
      editing: editing?.service,
      booking:
          editing == null
              ? returnRoomServiceRecordsProvider().guestIn(widget.room.uuid)
              : editing.booking,
    );
    if (service == null || !mounted) return;
    setState(() => _isBusy = true);
    final error = await returnRoomServiceRecordsProvider().saveService(
      roomUuid: widget.room.uuid,
      service: service,
      editing: editing,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (error != null) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Not Saved',
              message: error,
            ),
      );
    }
  }

  void _removeService(ThemeProvider theme, RoomServiceEntry entry) {
    showDialog(
      context: context,
      builder:
          (dialogContext) => ConfirmationAlert(
            theme: theme,
            title: 'Remove Room Service?',
            message: 'Remove this room service entry?',
            action: () async {
              Navigator.of(dialogContext).pop();
              if (!mounted) return;
              setState(() => _isBusy = true);
              final error = await returnRoomServiceRecordsProvider()
                  .removeService(entry);
              if (!mounted) return;
              setState(() => _isBusy = false);
              if (error != null) {
                showDialog(
                  context: context,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Not Removed',
                        message: error,
                      ),
                );
              }
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final provider = returnRoomServiceRecordsProvider(context: context);
    returnBookingRecordsProvider(context: context);

    final days = _effectiveDays;
    final allEntries = provider.historyForRoom(widget.room.uuid);
    final filtered = filterRoomServiceEntriesByRange(
      allEntries,
      start: days.start,
      end: days.end,
    );
    final allowed = authorization(
      authorized: Authorizations().manageBookingRoomServices,
    );
    final isDateSet = _pickedDays != null;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 650),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Room Services History',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.h4.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.room.name,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Colors.grey.shade200),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Date: ${_daysLabel(days)} (${filtered.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => _openDatePicker(theme),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            Text(
                              isDateSet ? 'Clear Date' : 'Set Date',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            Icon(
                              isDateSet
                                  ? Icons.clear
                                  : Icons.date_range_outlined,
                              size: 17,
                              color: theme.lightModeColor.secColor100,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_isLoading)
              LinearProgressIndicator(
                minHeight: 2,
                color: theme.lightModeColor.prColor300,
                backgroundColor: Colors.grey.shade200,
              )
            else
              Divider(height: 1, color: Colors.grey.shade200),
            Flexible(
              child:
                  filtered.isEmpty
                      ? Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 40,
                        ),
                        child: Text(
                          'No room service records for ${_daysLabel(days)}.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      )
                      : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder:
                            (_, __) =>
                                Divider(height: 1, color: Colors.grey.shade200),
                        itemBuilder: (context, index) {
                          final entry = filtered[index];
                          final service = entry.service;
                          final canChange =
                              allowed &&
                              roomServiceEntryBlockedReason(
                                    entry,
                                    isRoomRestricted:
                                        widget.room.ordersRestricted,
                                    restrictedReason:
                                        widget.room.restrictedReason,
                                  ) ==
                                  null;
                          return ListTile(
                            dense: true,
                            mouseCursor:
                                canChange ? SystemMouseCursors.click : null,
                            onTap:
                                canChange && !_isBusy
                                    ? () => _saveService(theme, editing: entry)
                                    : null,
                            title: Text(
                              service.note ?? 'Room service',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${formatDateWithTime(service.time)}  |  ${service.subStaffName ?? 'No attendant'}  |  ${entry.guestText}',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                              ),
                            ),
                            trailing:
                                canChange
                                    ? IconButton(
                                      tooltip: 'Remove Room Service',
                                      mouseCursor: SystemMouseCursors.click,
                                      onPressed:
                                          _isBusy
                                              ? null
                                              : () =>
                                                  _removeService(theme, entry),
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 20,
                                        color: Colors.red.shade600,
                                      ),
                                    )
                                    : null,
                          );
                        },
                      ),
            ),
          ],
        ),
      ),
    );
  }
}
