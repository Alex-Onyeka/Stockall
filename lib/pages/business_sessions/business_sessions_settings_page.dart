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
    _controlledRecords =
        shop?.sessionControlledRecords != null
            ? Set<String>.from(shop!.sessionControlledRecords!)
            : Set<String>.from(BusinessSessionRecordTypes.all);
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
        if (isOpen) {
          _autoOpenTime = picked;
        } else {
          _autoCloseTime = picked;
        }
      });
    }
  }

  Future<void> _save(ThemeProvider theme) async {
    if (_saving) return;
    final shopProvider = returnShopProvider();
    final sessionProvider = returnBusinessSessionProviderSingle();
    final wasEnabled =
        shopProvider.userShop()?.isBusinessSessionsEnabled ?? false;

    if (wasEnabled && !_enabled && sessionProvider.openSessions.isNotEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => ConfirmationAlert(
              theme: theme,
              title: 'Close Active Sessions?',
              message:
                  'There ${sessionProvider.openSessions.length == 1 ? 'is 1 open session' : 'are ${sessionProvider.openSessions.length} open sessions'}. '
                  'Disabling Business Open & Close will close all active sessions and revert to the standard 12:00 AM – 11:59 PM day.',
              action: () => Navigator.of(ctx).pop(true),
            ),
      );
      if (confirm != true) return;
      for (final s in List<BusinessSession>.from(sessionProvider.openSessions)) {
        await sessionProvider.closeSession(
          session: s,
          closeMode: BusinessCloseRule.manual,
          allowAutoImmediateOpen: false,
        );
      }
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
    );

    if (_enabled) {
      await sessionProvider.evaluateSchedules();
    }

    if (!mounted) return;
    setState(() => _saving = false);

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
                  _sectionLabel(theme, 'Opening Rule'),
                  _optionCard(
                    theme: theme,
                    selected: _openRule == BusinessOpenRule.manual,
                    title: 'Manual Open',
                    subtitle: 'Authorized staff manually opens business.',
                    onTap:
                        () => setState(
                          () => _openRule = BusinessOpenRule.manual,
                        ),
                  ),
                  _optionCard(
                    theme: theme,
                    selected: _openRule == BusinessOpenRule.autoImmediate,
                    title: 'Auto-Open Immediately on Close',
                    subtitle:
                        'Starts a new session right after closing (ideal for shift handovers).',
                    onTap:
                        () => setState(
                          () => _openRule = BusinessOpenRule.autoImmediate,
                        ),
                  ),
                  _optionCard(
                    theme: theme,
                    selected: _openRule == BusinessOpenRule.autoScheduled,
                    title: 'Auto-Open at Specific Time',
                    subtitle:
                        'Opens automatically at ${_formatTime(_autoOpenTime)}.',
                    onTap:
                        () => setState(
                          () => _openRule = BusinessOpenRule.autoScheduled,
                        ),
                    extra:
                        _openRule == BusinessOpenRule.autoScheduled
                            ? LayoutBuilder(
                              builder: (ctx, c) {
                                return MainButtonTransparent(
                                  themeProvider: theme,
                                  constraints: c,
                                  text:
                                      'Pick Open Time (${_formatTime(_autoOpenTime)})',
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
                    selected: _closeRule == BusinessCloseRule.manual,
                    title: 'Manual Close',
                    subtitle: 'Authorized staff manually closes business.',
                    onTap:
                        () => setState(
                          () => _closeRule = BusinessCloseRule.manual,
                        ),
                  ),
                  _optionCard(
                    theme: theme,
                    selected: _closeRule == BusinessCloseRule.autoScheduled,
                    title: 'Auto-Close at Specific Time',
                    subtitle:
                        'Closes automatically at ${_formatTime(_autoCloseTime)}.',
                    onTap:
                        () => setState(
                          () => _closeRule = BusinessCloseRule.autoScheduled,
                        ),
                    extra:
                        _closeRule == BusinessCloseRule.autoScheduled
                            ? LayoutBuilder(
                              builder: (ctx, c) {
                                return MainButtonTransparent(
                                  themeProvider: theme,
                                  constraints: c,
                                  text:
                                      'Pick Close Time (${_formatTime(_autoCloseTime)})',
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
                  const SizedBox(height: 14),
                  _sectionLabel(
                    theme,
                    'Controlled Record Types',
                    subtitle:
                        'Checked records are grouped by open/close sessions and blocked when closed. Unchecked records follow 12:00 AM – 11:59 PM.',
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
      return DesktopCenterContainer(
        mainWidget: Column(
          children: [
            const SizedBox(height: 10),
            Row(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () => Navigator.of(context).pop(),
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
      );
    }

    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Business Open & Close',
        backAction: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: _buildBody(context, theme, sessionProvider, false),
      ),
    );
  }
}
