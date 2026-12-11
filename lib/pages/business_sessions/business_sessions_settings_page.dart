import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/business_sessions/business_sessions_control_page.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

class BusinessSessionsSettingsPage extends StatefulWidget {
  const BusinessSessionsSettingsPage({super.key});

  @override
  State<BusinessSessionsSettingsPage> createState() =>
      _BusinessSessionsSettingsPageState();
}

class _BusinessSessionsSettingsPageState
    extends State<BusinessSessionsSettingsPage> {
  late bool _enabled;
  late String _openRule;
  late String _closeRule;
  TimeOfDay? _autoOpenTime;
  TimeOfDay? _autoCloseTime;
  late Set<String> _controlledRecords;
  String? _selectedScheduleDeptUuid; // null = General (Shop-Wide)
  late Map<String, DepartmentSessionSchedule> _deptSchedules;
  late bool _allowCloseWithOpenCarts;
  late bool _sessionPerDepartment;

  late bool _initialEnabled;
  late String _initialOpenRule;
  late String _initialCloseRule;
  TimeOfDay? _initialAutoOpenTime;
  TimeOfDay? _initialAutoCloseTime;
  late Set<String> _initialControlledRecords;
  late Map<String, DepartmentSessionSchedule> _initialDeptSchedules;
  late bool _initialAllowCloseWithOpenCarts;
  late bool _initialSessionPerDepartment;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final shop = returnShopProvider().userShop();
    _enabled = shop?.isBusinessSessionsEnabled ?? false;
    _openRule = shop?.effectiveBusinessOpenRule ?? BusinessOpenRule.manual;
    _closeRule = shop?.effectiveBusinessCloseRule ?? BusinessCloseRule.manual;
    _autoOpenTime =
        shop?.autoOpenTimeString != null
            ? parseTimeOfDay(shop!.autoOpenTimeString!)
            : const TimeOfDay(hour: 8, minute: 0);
    _autoCloseTime =
        shop?.autoCloseTimeString != null
            ? parseTimeOfDay(shop!.autoCloseTimeString!)
            : const TimeOfDay(hour: 22, minute: 0);
    // As TempShopClass.isRecordTypeControlled reads the saved list: none
    // or the legacy 6 is every type, and a list with every earlier type
    // has the types added since (Extra Service Orders) too.
    _controlledRecords = Set<String>.from(
      BusinessSessionRecordTypes.controlledKeys(
            shop?.sessionControlledRecords,
          ) ??
          BusinessSessionRecordTypes.all,
    );
    _deptSchedules = {};
    final rawDeptSchedules = shop?.departmentSessionSchedules;
    if (rawDeptSchedules != null) {
      rawDeptSchedules.forEach((k, v) {
        if (v is Map) {
          _deptSchedules[k] = DepartmentSessionSchedule.fromJson(
            Map<String, dynamic>.from(v),
          );
        }
      });
    }
    _allowCloseWithOpenCarts = shop?.allowCloseWithOpenCarts ?? false;
    _sessionPerDepartment = shop?.sessionPerDepartment ?? true;
    _syncInitialSnapshots();
  }

  void _syncInitialSnapshots() {
    _initialEnabled = _enabled;
    _initialOpenRule = _openRule;
    _initialCloseRule = _closeRule;
    _initialAutoOpenTime = _autoOpenTime;
    _initialAutoCloseTime = _autoCloseTime;
    _initialControlledRecords = Set<String>.from(_controlledRecords);
    _initialDeptSchedules = _deptSchedules.map((k, v) => MapEntry(k, v));
    _initialAllowCloseWithOpenCarts = _allowCloseWithOpenCarts;
    _initialSessionPerDepartment = _sessionPerDepartment;
  }

  bool get _hasUnsavedChanges {
    if (_enabled != _initialEnabled) return true;
    if (_allowCloseWithOpenCarts != _initialAllowCloseWithOpenCarts) return true;
    if (_sessionPerDepartment != _initialSessionPerDepartment) return true;
    if (_openRule != _initialOpenRule) return true;
    if (_closeRule != _initialCloseRule) return true;
    if (_openRule == BusinessOpenRule.autoScheduled &&
        _autoOpenTime != _initialAutoOpenTime) {
      return true;
    }
    if (_closeRule == BusinessCloseRule.autoScheduled &&
        _autoCloseTime != _initialAutoCloseTime) {
      return true;
    }
    if (_controlledRecords.length != _initialControlledRecords.length ||
        !_controlledRecords.containsAll(_initialControlledRecords)) {
      return true;
    }
    final curJson = jsonEncode(
      _deptSchedules.map((k, v) => MapEntry(k, v.toJson())),
    );
    final initJson = jsonEncode(
      _initialDeptSchedules.map((k, v) => MapEntry(k, v.toJson())),
    );
    if (curJson != initJson) return true;
    return false;
  }

  Future<void> _handleExit(ThemeProvider theme) async {
    if (!_hasUnsavedChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => ConfirmationAlert(
            theme: theme,
            title: 'Discard Changes?',
            message:
                'You have unsaved changes. If you exit now without saving, your changes will be discarded.',
            action: () => Navigator.of(ctx).pop(true),
          ),
    );
    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  String _formatTime(TimeOfDay? time) {
    if (time == null) return 'Not set';
    final h = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final m = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  Future<void> _pickTime({
    required ThemeProvider theme,
    required bool isOpen,
  }) async {
    final picked = await myTimePickerAction(theme, context);
    if (picked != null && mounted) {
      setState(() {
        final deptUuid = _selectedScheduleDeptUuid;
        if (deptUuid == null) {
          if (isOpen) {
            _autoOpenTime = picked;
          } else {
            _autoCloseTime = picked;
          }
        } else {
          final cur = _deptSchedules[deptUuid];
          if (cur != null) {
            final timeStr = timeOfDayToPostgres(picked);
            _deptSchedules[deptUuid] = cur.copyWith(
              autoOpenTimeString: isOpen ? timeStr : cur.autoOpenTimeString,
              autoCloseTimeString: isOpen ? cur.autoCloseTimeString : timeStr,
            );
          }
        }
      });
    }
  }

  String get _currentOpenRule {
    final deptUuid = _selectedScheduleDeptUuid;
    if (deptUuid == null) return _openRule;
    return _deptSchedules[deptUuid]?.openRule ?? _openRule;
  }

  String get _currentCloseRule {
    final deptUuid = _selectedScheduleDeptUuid;
    if (deptUuid == null) return _closeRule;
    return _deptSchedules[deptUuid]?.closeRule ?? _closeRule;
  }

  TimeOfDay? get _currentAutoOpenTime {
    final deptUuid = _selectedScheduleDeptUuid;
    if (deptUuid == null) return _autoOpenTime;
    final raw = _deptSchedules[deptUuid]?.autoOpenTimeString;
    if (raw != null) return parseTimeOfDay(raw);
    return _autoOpenTime;
  }

  TimeOfDay? get _currentAutoCloseTime {
    final deptUuid = _selectedScheduleDeptUuid;
    if (deptUuid == null) return _autoCloseTime;
    final raw = _deptSchedules[deptUuid]?.autoCloseTimeString;
    if (raw != null) return parseTimeOfDay(raw);
    return _autoCloseTime;
  }

  void _setCurrentOpenRule(String rule) {
    final deptUuid = _selectedScheduleDeptUuid;
    if (deptUuid == null) {
      _openRule = rule;
    } else if (_deptSchedules.containsKey(deptUuid)) {
      final cur = _deptSchedules[deptUuid]!;
      _deptSchedules[deptUuid] = cur.copyWith(
        openRule: rule,
        autoOpenTimeString:
            rule == BusinessOpenRule.autoScheduled
                ? (cur.autoOpenTimeString ?? timeOfDayToPostgres(_autoOpenTime))
                : cur.autoOpenTimeString,
      );
    }
  }

  void _setCurrentCloseRule(String rule) {
    final deptUuid = _selectedScheduleDeptUuid;
    if (deptUuid == null) {
      _closeRule = rule;
    } else if (_deptSchedules.containsKey(deptUuid)) {
      final cur = _deptSchedules[deptUuid]!;
      _deptSchedules[deptUuid] = cur.copyWith(
        closeRule: rule,
        autoCloseTimeString:
            rule == BusinessCloseRule.autoScheduled
                ? (cur.autoCloseTimeString ??
                    timeOfDayToPostgres(_autoCloseTime))
                : cur.autoCloseTimeString,
      );
    }
  }

  Future<void> _save(ThemeProvider theme) async {
    if (_saving) return;
    final proceedSave = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => ConfirmationAlert(
            theme: theme,
            title: 'Save Settings?',
            message:
                'Are you sure you want to save these Business Open & Close settings?',
            action: () => Navigator.of(ctx).pop(true),
          ),
    );
    if (proceedSave != true || !mounted) return;

    final shopProvider = returnShopProvider();
    final sessionProvider = returnBusinessSessionProviderSingle();
    final wasEnabled =
        shopProvider.userShop()?.isBusinessSessionsEnabled ?? false;
    final wasPerDept =
        shopProvider.userShop()?.sessionPerDepartment ?? true;

    if (_enabled && _controlledRecords.isEmpty) {
      final proceedEmpty = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => ConfirmationAlert(
              theme: theme,
              title: 'No Record Types Selected',
              message:
                  'You have not selected any record types to be controlled by Business Open & Close. Staff will still be able to create all records even when business is closed. Proceed?',
              actionButtonText: 'Proceed',
              action: () => Navigator.of(ctx).pop(true),
            ),
      );
      if (proceedEmpty != true) return;
    }

    bool shouldCloseActive = false;
    if (((wasEnabled && !_enabled) ||
            (wasEnabled && _enabled && wasPerDept != _sessionPerDepartment)) &&
        sessionProvider.openSessions.isNotEmpty) {
      final isDisabling = !_enabled;
      final confirm = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => ConfirmationAlert(
              theme: theme,
              title: 'Close Active Sessions?',
              message:
                  'There ${sessionProvider.openSessions.length == 1 ? 'is 1 open session' : 'are ${sessionProvider.openSessions.length} open sessions'}. '
                  '${isDisabling ? 'Disabling Business Open & Close will close all active sessions and revert to the standard 12:00 AM – 11:59 PM day.' : 'Switching between Shop-Wide and Per-Department session management will close all currently open sessions first.'}',
              action: () => Navigator.of(ctx).pop(true),
            ),
      );
      if (confirm != true) return;
      shouldCloseActive = true;
    }

    setState(() => _saving = true);
    final res = await shopProvider.updateBusinessSessionSettings(
      enableBusinessSessions: _enabled,
      businessOpenRule: _openRule,
      businessCloseRule: _closeRule,
      autoOpenTimeString:
          _openRule == BusinessOpenRule.autoScheduled && _autoOpenTime != null
              ? timeOfDayToPostgres(_autoOpenTime)
              : null,
      autoCloseTimeString:
          _closeRule == BusinessCloseRule.autoScheduled && _autoCloseTime != null
              ? timeOfDayToPostgres(_autoCloseTime)
              : null,
      clearAutoOpenTime: _openRule != BusinessOpenRule.autoScheduled,
      clearAutoCloseTime: _closeRule != BusinessCloseRule.autoScheduled,
      sessionControlledRecords: _controlledRecords.toList(),
      departmentSessionSchedules:
          _deptSchedules.isEmpty
              ? null
              : _deptSchedules.map((k, v) => MapEntry(k, v.toJson())),
      updateDepartmentSchedules: true,
      allowCloseWithOpenCarts: _allowCloseWithOpenCarts,
      sessionPerDepartment: _sessionPerDepartment,
    );

    if (res == 1 && shouldCloseActive) {
      for (final s in List<BusinessSession>.from(sessionProvider.openSessions)) {
        await sessionProvider.closeSession(
          session: s,
          closeMode: BusinessCloseRule.manual,
          allowAutoImmediateOpen: false,
        );
      }
    }

    if (res == 1 && _enabled) {
      await sessionProvider.evaluateSchedules();
    }

    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res == 1) {
        _syncInitialSnapshots();
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res == 1
              ? 'Business Open & Close settings saved.'
              : 'Failed to save settings. Please try again.',
        ),
      ),
    );
  }

  Widget _sectionLabel(ThemeProvider theme, String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: theme.mobileTexts.b2.fontSize,
              color: theme.lightModeColor.shadesColorBlack,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _optionCard({
    required ThemeProvider theme,
    required bool selected,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? extra,
  }) {
    final pr = theme.lightModeColor.prColor300;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          mouseCursor: SystemMouseCursors.click,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? pr.withValues(alpha: 0.06) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? pr : Colors.grey.shade300,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 20,
                      color: selected ? pr : Colors.grey.shade500,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: theme.lightModeColor.shadesColorBlack,
                            ),
                          ),
                          const SizedBox(height: 2),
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
                  ],
                ),
                if (extra != null) ...[
                  const SizedBox(height: 10),
                  extra,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ThemeProvider theme,
    BusinessSessionProvider sessionProvider,
    bool isDesktop,
  ) {
    final canManage = canUserManageBusinessSessionSettings();
    final shop = context.watch<ShopProvider>().userShop();

    if (!canManage) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'You do not have permission to configure Business Open & Close settings.',
            textAlign: TextAlign.center,
            style: theme.mobileTexts.b3.textStyleNormal,
          ),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 20 : 20,
              vertical: 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Enable Business Open & Close',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: theme.mobileTexts.b3.fontSize,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Track sales & selected records by open/close periods instead of 12:00 AM – 11:59 PM.',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      MyToggleButton(
                        isSmall: true,
                        theme: theme,
                        boolValue: _enabled,
                        toggle: () => setState(() => _enabled = !_enabled),
                      ),
                    ],
                  ),
                ),
                if (shop?.isBusinessSessionsEnabled == true &&
                    canUserOpenCloseBusiness()) ...[
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return MainButtonTransparent(
                        themeProvider: theme,
                        constraints: constraints,
                        text:
                            'Open / Close Business (${sessionProvider.openSessions.length} Active)',
                        action: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => const BusinessSessionsControlPage(),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
                if (_enabled) ...[
                  const SizedBox(height: 20),
                  Builder(
                    builder: (context) {
                      final deptProvider = context.watch<DepartmentProvider>();
                      final manageDepts = shop?.manageDepartments == true;
                      final showScopePicker =
                          manageDepts &&
                          _sessionPerDepartment &&
                          deptProvider.departments.isNotEmpty;
                      final effectiveSelectedDeptUuid =
                          showScopePicker ? _selectedScheduleDeptUuid : null;
                      final isDeptSelected = effectiveSelectedDeptUuid != null;
                      final hasCustomDeptSchedule =
                          isDeptSelected &&
                          _deptSchedules.containsKey(effectiveSelectedDeptUuid);
                      final rulesDisabled =
                          isDeptSelected && !hasCustomDeptSchedule;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (manageDepts) ...[
                            _sectionLabel(
                              theme,
                              'Session Management Mode',
                              subtitle:
                                  'Choose whether sessions are opened and closed once for the entire shop or separately per department.',
                            ),
                            Row(
                              spacing: 10,
                              children: [
                                Expanded(
                                  child: _modeOptionCard(
                                    theme: theme,
                                    selected: !_sessionPerDepartment,
                                    icon: Icons.storefront_rounded,
                                    title: 'Shop-Wide',
                                    subtitle:
                                        'One session controls the whole shop',
                                    onTap: () {
                                      setState(() {
                                        _sessionPerDepartment = false;
                                        _selectedScheduleDeptUuid = null;
                                      });
                                    },
                                  ),
                                ),
                                Expanded(
                                  child: _modeOptionCard(
                                    theme: theme,
                                    selected: _sessionPerDepartment,
                                    icon: Icons.apartment_rounded,
                                    title: 'Per Department',
                                    subtitle:
                                        'Each department opens & closes separately',
                                    onTap: () {
                                      setState(() {
                                        _sessionPerDepartment = true;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                          ],
                          if (showScopePicker) ...[
                            _sectionLabel(
                              theme,
                              'Schedule Scope',
                              subtitle:
                                  'Configure the general shop-wide schedule (also used by No Department) or customize any department.',
                            ),
                            Builder(
                              builder: (context) {
                                final activeScopeUuid =
                                    _selectedScheduleDeptUuid == null ||
                                            deptProvider.departments.any(
                                              (d) =>
                                                  d.uuid ==
                                                  _selectedScheduleDeptUuid,
                                            )
                                        ? _selectedScheduleDeptUuid
                                        : null;
                                String selectedLabel =
                                    'General (Shop-Wide & No Department)';
                                if (activeScopeUuid != null) {
                                  final dept = deptProvider.departments
                                      .firstWhere(
                                        (d) => d.uuid == activeScopeUuid,
                                      );
                                  final hasOverride = _deptSchedules
                                      .containsKey(dept.uuid);
                                  selectedLabel =
                                      hasOverride
                                          ? '${dept.name} (Custom Schedule)'
                                          : '${dept.name} (Uses Shop-Wide)';
                                }

                                PopupMenuItem<String?> buildScopeItem({
                                  required String? uuid,
                                  required String label,
                                }) {
                                  final isSelected = activeScopeUuid == uuid;
                                  return PopupMenuItem<String?>(
                                    onTap: () {
                                      setState(
                                        () => _selectedScheduleDeptUuid = uuid,
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10.0,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              label,
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b3
                                                        .fontSize,
                                                fontWeight:
                                                    isSelected
                                                        ? FontWeight.bold
                                                        : null,
                                              ),
                                            ),
                                          ),
                                          Visibility(
                                            visible: isSelected,
                                            child: Icon(
                                              Icons.check,
                                              size: 17,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }

                                return PopupMenuButton<String?>(
                                  color: Colors.white,
                                  itemBuilder:
                                      (context) => [
                                        buildScopeItem(
                                          uuid: null,
                                          label:
                                              'General (Shop-Wide & No Department)',
                                        ),
                                        ...deptProvider.departments.map((d) {
                                          final hasOverride = _deptSchedules
                                              .containsKey(d.uuid);
                                          return buildScopeItem(
                                            uuid: d.uuid,
                                            label:
                                                hasOverride
                                                    ? '${d.name} (Custom Schedule)'
                                                    : '${d.name} (Uses Shop-Wide)',
                                          );
                                        }),
                                      ],
                                  child: Container(
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      10,
                                      8,
                                      10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      border: Border.all(
                                        color: Colors.grey.shade300,
                                      ),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            selectedLabel,
                                            style: TextStyle(
                                              fontSize:
                                                  theme.mobileTexts.b3.fontSize,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const Icon(Icons.keyboard_arrow_down),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (isDeptSelected) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Custom Department Schedule',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize:
                                                  theme.mobileTexts.b3.fontSize,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            hasCustomDeptSchedule
                                                ? 'Using custom opening & closing times for this department.'
                                                : 'Inheriting the general shop-wide opening & closing schedule.',
                                            style: TextStyle(
                                              fontSize:
                                                  theme.mobileTexts.b4.fontSize,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    MyToggleButton(
                                      theme: theme,
                                      boolValue: hasCustomDeptSchedule,
                                      toggle: () {
                                        setState(() {
                                          final id = _selectedScheduleDeptUuid!;
                                          if (hasCustomDeptSchedule) {
                                            _deptSchedules.remove(id);
                                          } else {
                                            _deptSchedules[id] =
                                                DepartmentSessionSchedule(
                                                  openRule: _openRule,
                                                  closeRule: _closeRule,
                                                  autoOpenTimeString:
                                                      timeOfDayToPostgres(
                                                        _autoOpenTime,
                                                      ),
                                                  autoCloseTimeString:
                                                      timeOfDayToPostgres(
                                                        _autoCloseTime,
                                                      ),
                                                );
                                          }
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                          ],
                          IgnorePointer(
                            ignoring: rulesDisabled,
                            child: Opacity(
                              opacity: rulesDisabled ? 0.5 : 1.0,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _sectionLabel(theme, 'Opening Rule'),
                                  _optionCard(
                                    theme: theme,
                                    selected:
                                        _currentOpenRule ==
                                        BusinessOpenRule.manual,
                                    title: 'Manual Open',
                                    subtitle:
                                        'Authorized staff manually opens business.',
                                    onTap:
                                        () => setState(
                                          () => _setCurrentOpenRule(
                                            BusinessOpenRule.manual,
                                          ),
                                        ),
                                  ),
                                  _optionCard(
                                    theme: theme,
                                    selected:
                                        _currentOpenRule ==
                                        BusinessOpenRule.autoImmediate,
                                    title: 'Auto-Open Immediately on Close',
                                    subtitle:
                                        'Starts a new session right after closing (ideal for shift handovers).',
                                    onTap:
                                        () => setState(
                                          () => _setCurrentOpenRule(
                                            BusinessOpenRule.autoImmediate,
                                          ),
                                        ),
                                  ),
                                  _optionCard(
                                    theme: theme,
                                    selected:
                                        _currentOpenRule ==
                                        BusinessOpenRule.autoScheduled,
                                    title: 'Auto-Open at Specific Time',
                                    subtitle:
                                        'Opens automatically at ${_formatTime(_currentAutoOpenTime)}.',
                                    onTap:
                                        () => setState(
                                          () => _setCurrentOpenRule(
                                            BusinessOpenRule.autoScheduled,
                                          ),
                                        ),
                                    extra:
                                        _currentOpenRule ==
                                                BusinessOpenRule.autoScheduled
                                            ? LayoutBuilder(
                                              builder: (ctx, c) {
                                                return MainButtonTransparent(
                                                  themeProvider: theme,
                                                  constraints: c,
                                                  text:
                                                      'Pick Open Time (${_formatTime(_currentAutoOpenTime)})',
                                                  action:
                                                      () => _pickTime(
                                                        theme: theme,
                                                        isOpen: true,
                                                      ),
                                                );
                                              },
                                            )
                                            : null,
                                  ),
                                  const SizedBox(height: 14),
                                  _sectionLabel(theme, 'Closing Rule'),
                                  _optionCard(
                                    theme: theme,
                                    selected:
                                        _currentCloseRule ==
                                        BusinessCloseRule.manual,
                                    title: 'Manual Close',
                                    subtitle:
                                        'Authorized staff manually closes business.',
                                    onTap:
                                        () => setState(
                                          () => _setCurrentCloseRule(
                                            BusinessCloseRule.manual,
                                          ),
                                        ),
                                  ),
                                  _optionCard(
                                    theme: theme,
                                    selected:
                                        _currentCloseRule ==
                                        BusinessCloseRule.autoScheduled,
                                    title: 'Auto-Close at Specific Time',
                                    subtitle:
                                        'Closes automatically at ${_formatTime(_currentAutoCloseTime)}.',
                                    onTap:
                                        () => setState(
                                          () => _setCurrentCloseRule(
                                            BusinessCloseRule.autoScheduled,
                                          ),
                                        ),
                                    extra:
                                        _currentCloseRule ==
                                                BusinessCloseRule.autoScheduled
                                            ? LayoutBuilder(
                                              builder: (ctx, c) {
                                                return MainButtonTransparent(
                                                  themeProvider: theme,
                                                  constraints: c,
                                                  text:
                                                      'Pick Close Time (${_formatTime(_currentAutoCloseTime)})',
                                                  action:
                                                      () => _pickTime(
                                                        theme: theme,
                                                        isOpen: false,
                                                      ),
                                                );
                                              },
                                            )
                                            : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _sectionLabel(theme, 'Closing Safeguard'),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: InkWell(
                      onTap: () {
                        setState(
                          () =>
                              _allowCloseWithOpenCarts =
                                  !_allowCloseWithOpenCarts,
                        );
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _allowCloseWithOpenCarts
                                  ? Icons.check_box_rounded
                                  : Icons.check_box_outline_blank_rounded,
                              size: 20,
                              color:
                                  _allowCloseWithOpenCarts
                                      ? theme.lightModeColor.prColor300
                                      : Colors.grey.shade500,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Allow Closing with Unchecked-Out Carts',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: theme.mobileTexts.b3.fontSize,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'When unchecked, staff must check out or clear all open carts before business can be closed.',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: _sectionLabel(
                          theme,
                          'Controlled Record Types',
                          subtitle:
                              'Checked records are grouped by open/close sessions and blocked when closed. Unchecked records follow 12:00 AM – 11:59 PM.',
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (_controlledRecords.length ==
                                BusinessSessionRecordTypes.all.length) {
                              _controlledRecords.clear();
                            } else {
                              _controlledRecords = Set<String>.from(
                                BusinessSessionRecordTypes.all,
                              );
                            }
                          });
                        },
                        child: Text(
                          _controlledRecords.length ==
                                  BusinessSessionRecordTypes.all.length
                              ? 'Unselect All'
                              : 'Select All',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.w600,
                            color: theme.lightModeColor.prColor300,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      children:
                          BusinessSessionRecordTypes.all.map((key) {
                            final checked = _controlledRecords.contains(key);
                            return InkWell(
                              onTap: () {
                                setState(() {
                                  if (checked) {
                                    _controlledRecords.remove(key);
                                  } else {
                                    _controlledRecords.add(key);
                                  }
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      checked
                                          ? Icons.check_box_rounded
                                          : Icons.check_box_outline_blank_rounded,
                                      size: 20,
                                      color:
                                          checked
                                              ? theme.lightModeColor.prColor300
                                              : Colors.grey.shade500,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        BusinessSessionRecordTypes.labelFor(
                                          key,
                                        ),
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b3.fontSize,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 20 : 20,
            8,
            isDesktop ? 20 : 20,
            isDesktop ? 14 : 18,
          ),
          child:
              _saving
                  ? SizedBox(
                    height: 46,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                  )
                  : MainButtonP(
                    themeProvider: theme,
                    text: 'Save Settings',
                    action: () => _save(theme),
                  ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final sessionProvider = context.watch<BusinessSessionProvider>();
    final isDesktop = screenWidth(context) >= mobileScreen;

    if (isDesktop) {
      return PopScope(
        canPop: !_hasUnsavedChanges,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            _handleExit(theme);
          }
        },
        child: DesktopCenterContainer(
          mainWidget: Column(
            children: [
              const SizedBox(height: 10),
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      onTap: () => _handleExit(theme),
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
                    children: [
                      Text(
                        'Business Open & Close',
                        style: TextStyle(
                          color: theme.lightModeColor.shadesColorBlack,
                          fontSize: theme.mobileTexts.h4.fontSize,
                          fontWeight: theme.mobileTexts.h3.fontWeightBold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Configure manual or scheduled open & close rules.',
                        style: theme.mobileTexts.b3.textStyleNormal,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            Expanded(
              child: _buildBody(context, theme, sessionProvider, true),
            ),
          ],
        ),
      ),
      );
    }

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleExit(theme);
        }
      },
      child: Scaffold(
        appBar: appBar(
          context: context,
          title: 'Business Open & Close',
          backAction: () => _handleExit(theme),
        ),
        body: SafeArea(
          child: _buildBody(context, theme, sessionProvider, false),
        ),
      ),
    );
  }

  Widget _modeOptionCard({
    required ThemeProvider theme,
    required bool selected,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final prColor = theme.lightModeColor.prColor300;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:
                selected
                    ? prColor.withValues(alpha: 0.08)
                    : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  selected
                      ? prColor.withValues(alpha: 0.65)
                      : Colors.grey.shade300,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    icon,
                    size: 18,
                    color: selected ? prColor : Colors.grey.shade600,
                  ),
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: selected ? prColor : Colors.grey.shade400,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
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
      ),
    );
  }
}
