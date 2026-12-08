import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/business_sessions/business_sessions_control_page.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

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

  Future<void> _pickTime({required bool isOpen}) async {
    final initial =
        isOpen
            ? (_autoOpenTime ?? const TimeOfDay(hour: 8, minute: 0))
            : (_autoCloseTime ?? const TimeOfDay(hour: 22, minute: 0));
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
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

  Future<void> _save() async {
    if (_saving) return;
    final shopProvider = returnShopProvider();
    final sessionProvider = returnBusinessSessionProviderSingle();
    final wasEnabled = shopProvider.userShop()?.isBusinessSessionsEnabled ?? false;

    // If disabling while sessions are open, confirm closing active sessions.
    if (wasEnabled && !_enabled && sessionProvider.openSessions.isNotEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Close Active Sessions?'),
          content: Text(
            'There ${sessionProvider.openSessions.length == 1 ? 'is 1 open session' : 'are ${sessionProvider.openSessions.length} open sessions'}. '
            'Disabling Business Open & Close will close all active sessions and revert to the standard 12:00 AM – 11:59 PM day.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Close & Disable'),
            ),
          ],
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

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final canManage = canUserManageBusinessSessionSettings();
    final sessionProvider = context.watch<BusinessSessionProvider>();
    final shopProvider = context.watch<ShopProvider>();
    final shop = shopProvider.userShop();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Open & Close'),
        actions: [
          if (shop?.isBusinessSessionsEnabled == true)
            TextButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const BusinessSessionsControlPage(),
                  ),
                );
              },
              icon: const Icon(Icons.storefront_rounded),
              label: const Text('Open / Close'),
            ),
        ],
      ),
      body:
          !canManage
              ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'You do not have permission to configure Business Open & Close settings.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SwitchListTile(
                    title: const Text(
                      'Enable Business Open & Close',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Track sales and selected records by explicit open/close periods instead of 12:00 AM – 11:59 PM.',
                    ),
                    value: _enabled,
                    onChanged: (v) => setState(() => _enabled = v),
                  ),
                  if (_enabled) ...[
                    const Divider(height: 24),
                    Text(
                      'Opening Rule',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                    const SizedBox(height: 8),
                    RadioListTile<String>(
                      title: const Text('Manual Open'),
                      subtitle: const Text(
                        'Authorized staff manually opens business.',
                      ),
                      value: BusinessOpenRule.manual,
                      groupValue: _openRule,
                      onChanged: (v) => setState(() => _openRule = v!),
                    ),
                    RadioListTile<String>(
                      title: const Text('Auto-Open Immediately on Close'),
                      subtitle: const Text(
                        'Starts a new session right after closing (ideal for shift handovers).',
                      ),
                      value: BusinessOpenRule.autoImmediate,
                      groupValue: _openRule,
                      onChanged: (v) => setState(() => _openRule = v!),
                    ),
                    RadioListTile<String>(
                      title: const Text('Auto-Open at Specific Time'),
                      subtitle: Text(
                        'Opens automatically at ${_formatTime(_autoOpenTime)}',
                      ),
                      value: BusinessOpenRule.autoScheduled,
                      groupValue: _openRule,
                      onChanged: (v) => setState(() => _openRule = v!),
                    ),
                    if (_openRule == BusinessOpenRule.autoScheduled)
                      Padding(
                        padding: const EdgeInsets.only(left: 16, bottom: 8),
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isOpen: true),
                          icon: const Icon(Icons.access_time_rounded),
                          label: Text(
                            'Auto-Open Time: ${_formatTime(_autoOpenTime)}',
                          ),
                        ),
                      ),
                    const Divider(height: 24),
                    Text(
                      'Closing Rule',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                    const SizedBox(height: 8),
                    RadioListTile<String>(
                      title: const Text('Manual Close'),
                      subtitle: const Text(
                        'Authorized staff manually closes business.',
                      ),
                      value: BusinessCloseRule.manual,
                      groupValue: _closeRule,
                      onChanged: (v) => setState(() => _closeRule = v!),
                    ),
                    RadioListTile<String>(
                      title: const Text('Auto-Close at Specific Time'),
                      subtitle: Text(
                        'Closes automatically at ${_formatTime(_autoCloseTime)}',
                      ),
                      value: BusinessCloseRule.autoScheduled,
                      groupValue: _closeRule,
                      onChanged: (v) => setState(() => _closeRule = v!),
                    ),
                    if (_closeRule == BusinessCloseRule.autoScheduled)
                      Padding(
                        padding: const EdgeInsets.only(left: 16, bottom: 8),
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isOpen: false),
                          icon: const Icon(Icons.access_time_rounded),
                          label: Text(
                            'Auto-Close Time: ${_formatTime(_autoCloseTime)}',
                          ),
                        ),
                      ),
                    const Divider(height: 24),
                    Text(
                      'Controlled Record Types',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Checked records are grouped by open/close sessions and blocked when business is closed. Unchecked records follow the standard 12:00 AM – 11:59 PM day.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    ...BusinessSessionRecordTypes.all.map((key) {
                      final checked = _controlledRecords.contains(key);
                      return CheckboxListTile(
                        title: Text(BusinessSessionRecordTypes.labelFor(key)),
                        value: checked,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _controlledRecords.add(key);
                            } else {
                              _controlledRecords.remove(key);
                            }
                          });
                        },
                      );
                    }),
                  ],
                  const SizedBox(height: 20),
                  if (sessionProvider.openSessions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Currently active sessions: ${sessionProvider.openSessions.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child:
                          _saving
                              ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : const Text('Save Settings'),
                    ),
                  ),
                ],
              ),
    );
  }
}
