import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/early_checkin_billing_menu.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/providers/theme_provider.dart';

class RoomSettingsPage extends StatefulWidget {
  const RoomSettingsPage({super.key});

  @override
  State<RoomSettingsPage> createState() => _RoomSettingsPageState();
}

class _RoomSettingsPageState extends State<RoomSettingsPage> {
  late TimeOfDay startTime;
  late TimeOfDay endTime;
  late bool autoReadyEnabled;
  late final TextEditingController minutesController;
  late bool allowGracePeriod;
  late final TextEditingController graceMinutesController;
  // Manage Bookings Under Department; has an effect only with Manage
  // Departments on.
  late bool departmentsOn;
  late bool bookingsUnderDepartment;
  late bool savedBookingsUnderDepartment;
  late int defaultEarlyCheckInBillingMode;
  late final TextEditingController customExtraHoursController;
  late int defaultLateCheckOutBillingMode;
  late final TextEditingController customLateCheckOutController;
  late int roomChangeBillingPolicy;

  // Saved snapshot for detecting unsaved changes on exit.
  late TimeOfDay _savedStartTime;
  late TimeOfDay _savedEndTime;
  late bool _savedAutoReadyEnabled;
  late String _savedMinutesText;
  late bool _savedAllowGracePeriod;
  late String _savedGraceMinutesText;
  late int _savedEarlyMode;
  late String _savedEarlyCustomText;
  late int _savedLateMode;
  late String _savedLateCustomText;
  late int _savedRoomChangePolicy;

  void _snapshotSavedValues() {
    _savedStartTime = startTime;
    _savedEndTime = endTime;
    _savedAutoReadyEnabled = autoReadyEnabled;
    _savedMinutesText = minutesController.text.trim();
    _savedAllowGracePeriod = allowGracePeriod;
    _savedGraceMinutesText = graceMinutesController.text.trim();
    savedBookingsUnderDepartment = bookingsUnderDepartment;
    _savedEarlyMode = defaultEarlyCheckInBillingMode;
    _savedEarlyCustomText = customExtraHoursController.text.trim();
    _savedLateMode = defaultLateCheckOutBillingMode;
    _savedLateCustomText = customLateCheckOutController.text.trim();
    _savedRoomChangePolicy = roomChangeBillingPolicy;
  }

  bool get _hasUnsavedChanges {
    return startTime != _savedStartTime ||
        endTime != _savedEndTime ||
        autoReadyEnabled != _savedAutoReadyEnabled ||
        (autoReadyEnabled &&
            minutesController.text.trim() != _savedMinutesText) ||
        allowGracePeriod != _savedAllowGracePeriod ||
        (allowGracePeriod &&
            graceMinutesController.text.trim() != _savedGraceMinutesText) ||
        (departmentsOn &&
            bookingsUnderDepartment != savedBookingsUnderDepartment) ||
        defaultEarlyCheckInBillingMode != _savedEarlyMode ||
        (defaultEarlyCheckInBillingMode == FullTimeBillingMode.customAmount &&
            customExtraHoursController.text.trim() != _savedEarlyCustomText) ||
        defaultLateCheckOutBillingMode != _savedLateMode ||
        (defaultLateCheckOutBillingMode == FullTimeBillingMode.customAmount &&
            customLateCheckOutController.text.trim() !=
                _savedLateCustomText) ||
        roomChangeBillingPolicy != _savedRoomChangePolicy;
  }

  Future<void> _handleBack(ThemeProvider theme) async {
    if (!_hasUnsavedChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final shouldExit = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Exit Without Saving?',
      message:
          'You have unsaved changes in Room Settings. Your settings will not be saved if you exit now.',
      actionButtonText: 'Exit Without Saving',
    );
    if (shouldExit && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void initState() {
    super.initState();
    final shop = returnShopProvider().userShop();
    departmentsOn = shop?.manageDepartments == true;
    bookingsUnderDepartment = shop?.manageBookingsUnderDepartment ?? true;
    savedBookingsUnderDepartment = bookingsUnderDepartment;
    startTime =
        shop?.effectiveBookingStartTime ??
        const TimeOfDay(hour: 12, minute: 0);
    endTime =
        shop?.effectiveBookingEndTime ?? const TimeOfDay(hour: 12, minute: 0);
    final mins = shop?.roomCleaningMinutes;
    autoReadyEnabled = mins != null && mins > 0;
    minutesController = TextEditingController(
      text: (mins != null && mins > 0 ? mins : 15).toString(),
    );
    final graceMins = shop?.overstayGraceMinutes;
    allowGracePeriod = graceMins != null && graceMins > 0;
    graceMinutesController = TextEditingController(
      text: (graceMins != null && graceMins > 0 ? graceMins : 15).toString(),
    );
    defaultEarlyCheckInBillingMode =
        shop?.effectiveDefaultEarlyCheckInBillingMode ??
        FullTimeBillingMode.roundUp;
    final defaultEarlyCustom = shop?.defaultEarlyCheckInCustomAmount;
    customExtraHoursController = TextEditingController(
      text:
          defaultEarlyCustom != null && defaultEarlyCustom > 0
              ? formatLargeNumberDouble(defaultEarlyCustom)
              : '',
    );
    defaultLateCheckOutBillingMode =
        shop?.effectiveDefaultLateCheckOutBillingMode ??
        FullTimeBillingMode.roundUp;
    final defaultLateCustom = shop?.defaultLateCheckOutCustomAmount;
    customLateCheckOutController = TextEditingController(
      text:
          defaultLateCustom != null && defaultLateCustom > 0
              ? formatLargeNumberDouble(defaultLateCustom)
              : '',
    );
    roomChangeBillingPolicy =
        shop?.effectiveRoomChangeBillingPolicy ??
        RoomChangeBillingPolicy.chooseDuringChange;
    _snapshotSavedValues();
  }

  @override
  void dispose() {
    minutesController.dispose();
    graceMinutesController.dispose();
    customExtraHoursController.dispose();
    customLateCheckOutController.dispose();
    super.dispose();
  }

  String _toDbTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _save(ThemeProvider theme) async {
    int? cleaningMinutes;
    if (autoReadyEnabled) {
      final parsed = int.tryParse(minutesController.text.trim());
      if (parsed == null || parsed <= 0) {
        showDialog(
          context: context,
          builder:
              (_) => InfoAlert(
                theme: theme,
                title: 'Invalid Minutes',
                message:
                    'Enter a positive number of minutes, or turn off auto-ready for manual housekeeping.',
              ),
        );
        return;
      }
      cleaningMinutes = parsed;
    }

    int? graceMinutes;
    if (allowGracePeriod) {
      final parsed = int.tryParse(graceMinutesController.text.trim());
      if (parsed == null || parsed <= 0) {
        showDialog(
          context: context,
          builder:
              (_) => InfoAlert(
                theme: theme,
                title: 'Invalid Grace Period',
                message:
                    'Enter a positive number of minutes, or turn off Allow Grace Period.',
              ),
        );
        return;
      }
      graceMinutes = parsed;
    }

    final bookingsChanged =
        departmentsOn &&
        bookingsUnderDepartment != savedBookingsUnderDepartment;
    if (bookingsChanged) {
      final ok = await confirmHotelAction(
        context: context,
        theme: theme,
        title:
            bookingsUnderDepartment
                ? 'Manage Bookings Under Department?'
                : 'Stop Managing Bookings Under Department?',
        message:
            bookingsUnderDepartment
                ? 'New bookings will belong to the department they are made in, and staff will see bookings by the department rules again. Bookings made while this was off stay in no department, so staff in every department can still see them.'
                : 'New bookings will belong to no department, and every staff member will see all bookings, whatever their department. Existing bookings keep their department and are scoped again if you turn this back on.',
      );
      if (!ok || !mounted) return;
    }

    double? defaultEarlyCustomAmount;
    if (defaultEarlyCheckInBillingMode == FullTimeBillingMode.customAmount) {
      final text = customExtraHoursController.text.trim();
      if (text.isNotEmpty) {
        final parsed = parseRoomAmount(text);
        if (parsed == null || parsed < 0) {
          showDialog(
            context: context,
            builder:
                (_) => InfoAlert(
                  theme: theme,
                  title: 'Invalid Custom Amount',
                  message:
                      'Enter a valid non-negative amount for the default early check-in charge.',
                ),
          );
          return;
        }
        defaultEarlyCustomAmount = parsed;
      }
    }

    double? defaultLateCustomAmount;
    if (defaultLateCheckOutBillingMode == FullTimeBillingMode.customAmount) {
      final text = customLateCheckOutController.text.trim();
      if (text.isNotEmpty) {
        final parsed = parseRoomAmount(text);
        if (parsed == null || parsed < 0) {
          showDialog(
            context: context,
            builder:
                (_) => InfoAlert(
                  theme: theme,
                  title: 'Invalid Custom Amount',
                  message:
                      'Enter a valid non-negative amount for the default late check-out charge.',
                ),
          );
          return;
        }
        defaultLateCustomAmount = parsed;
      }
    }

    final res = await returnShopProvider().updateRoomSettings(
      bookingStartTimeString: _toDbTime(startTime),
      bookingEndTimeString: _toDbTime(endTime),
      roomCleaningMinutes: cleaningMinutes,
      overstayGraceMinutes: graceMinutes,
      manageBookingsUnderDepartment:
          departmentsOn ? bookingsUnderDepartment : null,
      defaultEarlyCheckInBillingMode: defaultEarlyCheckInBillingMode,
      defaultEarlyCheckInCustomAmount: defaultEarlyCustomAmount,
      defaultLateCheckOutBillingMode: defaultLateCheckOutBillingMode,
      defaultLateCheckOutCustomAmount: defaultLateCustomAmount,
      roomChangeBillingPolicy: roomChangeBillingPolicy,
    );
    if (!mounted) return;
    if (res != 1) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Save Failed',
              message:
                  'Could not update room settings. Please check your connection and try again.',
            ),
      );
      return;
    }
    _snapshotSavedValues();
    // The booking lists read the new rule.
    returnBookingRecordsProvider().refreshVisibility();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          'Room settings saved.',
          style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final isLoading =
        returnShopProvider(context: context).roomSettingsLoading;
    final allowed = authorization(
      authorized: Authorizations().manageRoomSettings,
    );
    final isDesktop = screenWidth(context) > mobileScreen;

    final bodyContent =
        !allowed
            ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'You do not have permission to manage room settings.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
            )
            : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 24 : 16,
                      vertical: isDesktop ? 12 : 16,
                    ),
                    children: [
                _sectionTitle(theme, 'Default Booking Times'),
                const SizedBox(height: 4),
                Text(
                  'Used as the default start and check-out times when picking dates for a new booking.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 10),
                _timeCard(
                  theme: theme,
                  title: 'Default Booking Start Time',
                  subtitle: 'e.g. 12:30 PM or 1:00 PM check-in',
                  time: startTime,
                  onPick: () async {
                    final picked = await myTimePickerAction(
                      theme,
                      context,
                      initialTime: startTime,
                    );
                    if (picked != null) {
                      setState(() => startTime = picked);
                    }
                  },
                  onReset:
                      () => setState(
                        () =>
                            startTime = const TimeOfDay(
                              hour: 12,
                              minute: 0,
                            ),
                      ),
                ),
                const SizedBox(height: 10),
                _timeCard(
                  theme: theme,
                  title: 'Default Check-Out (End) Time',
                  subtitle: 'e.g. 12:00 PM next day check-out',
                  time: endTime,
                  onPick: () async {
                    final picked = await myTimePickerAction(
                      theme,
                      context,
                      initialTime: endTime,
                    );
                    if (picked != null) {
                      setState(() => endTime = picked);
                    }
                  },
                  onReset:
                      () => setState(
                        () =>
                            endTime = const TimeOfDay(
                              hour: 12,
                              minute: 0,
                            ),
                      ),
                ),
                const SizedBox(height: 22),
                _sectionTitle(theme, 'Early Check-In Default'),
                const SizedBox(height: 4),
                Text(
                  'Default billing behavior applied when creating a full-time booking with early check-in hours.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 10),
                _card(
                  child: EarlyCheckInBillingMenu(
                    theme: theme,
                    selectedMode: defaultEarlyCheckInBillingMode,
                    customAmountController: customExtraHoursController,
                    customAmountTitle: 'Default Early Check-In Custom Amount',
                    customAmountHint: 'Enter default early check-in amount',
                    onSelected: (mode) {
                      setState(() {
                        defaultEarlyCheckInBillingMode = mode;
                      });
                    },
                    onCustomAmountChanged: () => setState(() {}),
                  ),
                ),
                const SizedBox(height: 22),
                _sectionTitle(theme, 'Late Check-Out Default'),
                const SizedBox(height: 4),
                Text(
                  'Default billing behavior applied when a guest checks out past their booked check-out time.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 10),
                _card(
                  child: EarlyCheckInBillingMenu(
                    theme: theme,
                    selectedMode: defaultLateCheckOutBillingMode,
                    customAmountController: customLateCheckOutController,
                    customAmountTitle: 'Default Late Check-Out Custom Amount',
                    customAmountHint: 'Enter default late check-out amount',
                    onSelected: (mode) {
                      setState(() {
                        defaultLateCheckOutBillingMode = mode;
                      });
                    },
                    onCustomAmountChanged: () => setState(() {}),
                  ),
                ),
                const SizedBox(height: 22),
                _sectionTitle(theme, 'Room Change Billing'),
                const SizedBox(height: 4),
                Text(
                  'Choose how staff handle billing when moving a guest to another room mid-stay.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 10),
                _card(
                  child: Column(
                    spacing: 8,
                    children: [
                      for (final policy
                          in RoomChangeBillingPolicy.orderedPolicies)
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          mouseCursor: SystemMouseCursors.click,
                          onTap:
                              () => setState(
                                () => roomChangeBillingPolicy = policy,
                              ),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color:
                                  roomChangeBillingPolicy == policy
                                      ? theme.lightModeColor.prColor300
                                          .withValues(alpha: 0.06)
                                      : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color:
                                    roomChangeBillingPolicy == policy
                                        ? theme.lightModeColor.prColor300
                                        : Colors.grey.shade300,
                                width:
                                    roomChangeBillingPolicy == policy ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 10,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Icon(
                                    roomChangeBillingPolicy == policy
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    size: 20,
                                    color:
                                        roomChangeBillingPolicy == policy
                                            ? theme.lightModeColor.prColor300
                                            : Colors.grey.shade500,
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    spacing: 3,
                                    children: [
                                      Text(
                                        RoomChangeBillingPolicy.label(policy),
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b3.fontSize,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.grey.shade900,
                                        ),
                                      ),
                                      Text(
                                        RoomChangeBillingPolicy.description(
                                          policy,
                                        ),
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b4.fontSize,
                                          color: Colors.grey.shade600,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _sectionTitle(theme, 'Housekeeping After Check-Out'),
                const SizedBox(height: 4),
                Text(
                  'A room needs cleaning after check-out. It can become Ready by itself after a set time, or when staff mark it Ready.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 10),
                _card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Row(
                        spacing: 12,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 3,
                              children: [
                                Text(
                                  'Auto-Ready After Check-Out',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b3.fontSize,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  autoReadyEnabled
                                      ? 'The room becomes Ready the set minutes after check-out, unless staff mark it Ready sooner.'
                                      : 'Manual: staff must mark the room Ready on Room Details.',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          MyToggleButton(
                            isSmall: true,
                            boolValue: autoReadyEnabled,
                            theme: theme,
                            toggle: () {
                              setState(() {
                                autoReadyEnabled = !autoReadyEnabled;
                              });
                            },
                          ),
                        ],
                      ),
                      if (autoReadyEnabled) ...[
                        const Divider(height: 1),
                        Text(
                          'Cleaning Duration (Minutes)',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final mins in [5, 10, 15, 30, 45, 60])
                              ChoiceChip(
                                label: Text(
                                  '${mins}m',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                  ),
                                ),
                                selected:
                                    minutesController.text.trim() == '$mins',
                                selectedColor: theme.lightModeColor.prColor300
                                    .withValues(alpha: 0.15),
                                onSelected: (_) {
                                  setState(() {
                                    minutesController.text = '$mins';
                                  });
                                },
                              ),
                          ],
                        ),
                        TextField(
                          controller: minutesController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Minutes',
                            hintText: '15',
                            labelStyle: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            isDense: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _sectionTitle(theme, 'Overstay Grace Period'),
                const SizedBox(height: 4),
                Text(
                  'Choose whether guests get a free grace period after their booked check-out time before overstay charges apply.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 10),
                _card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Row(
                        spacing: 12,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 3,
                              children: [
                                Text(
                                  'Allow Grace Period',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b3.fontSize,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  allowGracePeriod
                                      ? 'Guests can check out up to the set minutes past their booked end without an overstay charge.'
                                      : 'No grace period: checking out past the booked end prompts for an overstay charge.',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          MyToggleButton(
                            isSmall: true,
                            boolValue: allowGracePeriod,
                            theme: theme,
                            toggle: () {
                              setState(() {
                                allowGracePeriod = !allowGracePeriod;
                              });
                            },
                          ),
                        ],
                      ),
                      if (allowGracePeriod) ...[
                        const Divider(height: 1),
                        Text(
                          'Grace Period (Minutes)',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final mins in [5, 10, 15, 30, 45, 60])
                              ChoiceChip(
                                label: Text(
                                  '${mins}m',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                  ),
                                ),
                                selected:
                                    graceMinutesController.text.trim() ==
                                    '$mins',
                                selectedColor: theme.lightModeColor.prColor300
                                    .withValues(alpha: 0.15),
                                onSelected: (_) {
                                  setState(() {
                                    graceMinutesController.text = '$mins';
                                  });
                                },
                              ),
                          ],
                        ),
                        TextField(
                          controller: graceMinutesController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Grace Period (Minutes)',
                            hintText: '15',
                            labelStyle: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            isDense: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _sectionTitle(theme, 'Bookings and Departments'),
                const SizedBox(height: 4),
                Text(
                  'Choose whether bookings belong to a department or are shared by all staff.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 10),
                _card(
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 3,
                          children: [
                            Text(
                              'Manage Bookings Under Department',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              !departmentsOn
                                  ? 'Turn on Manage Departments to use this.'
                                  : bookingsUnderDepartment
                                  ? 'Each booking belongs to the department it was made in. Staff see bookings by the department rules.'
                                  : 'Bookings belong to no department. Every staff member sees all bookings.',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IgnorePointer(
                        ignoring: !departmentsOn,
                        child: Opacity(
                          opacity: departmentsOn ? 1 : 0.4,
                          child: MyToggleButton(
                            isSmall: true,
                            boolValue: bookingsUnderDepartment,
                            theme: theme,
                            toggle: () {
                              setState(() {
                                bookingsUnderDepartment =
                                    !bookingsUnderDepartment;
                              });
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(color: Colors.grey.shade200),
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(
                      isDesktop ? 24 : 16,
                      24,
                      isDesktop ? 24 : 16,
                      12,
                    ),
                    child: MainButtonP(
                      themeProvider: theme,
                      text: isLoading ? 'Saving...' : 'Save Settings',
                      action: isLoading ? () {} : () => _save(theme),
                    ),
                  ),
                ),
              ],
            );

    if (!isDesktop) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handleBack(theme);
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: appBar(
            context: context,
            title: 'Room Settings',
            backAction: () => _handleBack(theme),
          ),
          body: bodyContent,
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack(theme);
      },
      child: DesktopCenterContainer(
        mainWidget: Column(
          children: [
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () => _handleBack(theme),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 15,
                    ),
                    child: const Icon(
                      color: Colors.grey,
                      size: 20,
                      Icons.arrow_back_ios_new_rounded,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  spacing: 4,
                  children: [
                    Text(
                      'Room Settings',
                      style: TextStyle(
                        color: theme.lightModeColor.shadesColorBlack,
                        fontSize: theme.mobileTexts.h4.fontSize,
                        fontWeight: theme.mobileTexts.h3.fontWeightBold,
                      ),
                    ),
                    Text(
                      'Configure default booking times and housekeeping.',
                      style: theme.mobileTexts.b4.textStyleNormal.copyWith(
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 50),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          Expanded(child: bodyContent),
        ],
      ),
      ),
    );
  }

  Widget _sectionTitle(ThemeProvider theme, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b2.fontSize,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: child,
    );
  }

  Widget _timeCard({
    required ThemeProvider theme,
    required String title,
    required String subtitle,
    required TimeOfDay time,
    required VoidCallback onPick,
    required VoidCallback onReset,
  }) {
    return _card(
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          if (time.hour != 12 || time.minute != 0)
            TextButton(
              onPressed: onReset,
              child: Text(
                'Reset',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(6),
            onTap: onPick,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: theme.lightModeColor.prColor300),
                color: theme.lightModeColor.prColor300.withValues(alpha: 0.08),
              ),
              child: Text(
                formatTimeOfDay(time),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                  color: theme.lightModeColor.prColor300,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
