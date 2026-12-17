import 'dart:async';
import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/text_fields/pin_code.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:stockall/services/easy_staff_login_service.dart';

/// Displays the linked shop's PIN-based staffs on the Login Page so a staff
/// member can tap their name and enter their 4-digit PIN to sign in.
class EasyStaffLoginSection extends StatefulWidget {
  final ThemeProvider theme;
  final VoidCallback onLoginSuccess;
  final VoidCallback onSwitchToManual;

  const EasyStaffLoginSection({
    super.key,
    required this.theme,
    required this.onLoginSuccess,
    required this.onSwitchToManual,
  });

  @override
  State<EasyStaffLoginSection> createState() => _EasyStaffLoginSectionState();
}

class _EasyStaffLoginSectionState extends State<EasyStaffLoginSection> {
  final _service = EasyStaffLoginService();

  bool _isLoading = true;
  String? _errorMessage;
  String? _shopName;
  bool _fromCache = false;
  List<EasyStaffItem> _staffs = const [];
  String? _selectedUsername;

  PinAttemptStatus _attemptStatus = const PinAttemptStatus(
    isLocked: false,
    failedAttempts: 0,
    remainingAttempts: EasyStaffLoginService.maxPinAttempts,
  );
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await _refreshAttemptStatus();
    await _loadStaffs();
  }

  Future<void> _refreshAttemptStatus() async {
    final status = await _service.getAttemptStatus();
    if (!mounted) return;
    setState(() => _attemptStatus = status);
    _syncLockoutTimer(status.isLocked);
  }

  void _syncLockoutTimer(bool isLocked) {
    _lockoutTimer?.cancel();
    if (!isLocked) return;
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final status = await _service.getAttemptStatus();
      if (!mounted) return;
      setState(() => _attemptStatus = status);
      if (!status.isLocked) {
        _lockoutTimer?.cancel();
      }
    });
  }

  Future<void> _loadStaffs() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    final result = await _service.fetchPinStaffs();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _staffs = result.staffs;
      _shopName = result.shopName;
      _fromCache = result.fromCache;
      _errorMessage = result.ok ? null : result.errorMessage;
    });
  }

  Future<void> _onStaffTap(EasyStaffItem staff) async {
    await _refreshAttemptStatus();
    if (!mounted) return;
    if (_attemptStatus.isLocked) return;

    // Temporarily store the clicked staff's username for PIN validation.
    setState(() => _selectedUsername = staff.username);

    final pinController = TextEditingController();
    final pinFocusNode = FocusNode();
    bool isSubmitting = false;
    String? dialogError;
    PinAttemptStatus localStatus = _attemptStatus;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> submitPin() async {
              if (isSubmitting) return;
              final username = _selectedUsername ?? staff.username;
              final pin = pinController.text.trim();

              final statusBefore = await _service.getAttemptStatus();
              if (statusBefore.isLocked) {
                localStatus = statusBefore;
                if (mounted) {
                  setState(() => _attemptStatus = statusBefore);
                  _syncLockoutTimer(true);
                }
                if (dialogContext.mounted) {
                  setDialogState(() {
                    dialogError =
                        'Too many failed attempts. Please wait ${EasyStaffLoginService.formatLockoutRemaining(statusBefore.remainingLockout ?? EasyStaffLoginService.lockoutDuration)}.';
                  });
                }
                return;
              }

              if (pin.length != 4) {
                setDialogState(() {
                  dialogError = 'Please enter your 4-digit PIN.';
                });
                return;
              }

              setDialogState(() {
                isSubmitting = true;
                dialogError = null;
              });

              final res = await AuthService().signInStaffWithPin(
                username: username,
                pin: pin,
              );

              if (!dialogContext.mounted) return;

              if (res.ok) {
                await _service.resetAttempts();
                if (mounted) {
                  _lockoutTimer?.cancel();
                  setState(() {
                    _selectedUsername = null;
                    _attemptStatus = const PinAttemptStatus(
                      isLocked: false,
                      failedAttempts: 0,
                      remainingAttempts: EasyStaffLoginService.maxPinAttempts,
                    );
                  });
                }
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
                widget.onLoginSuccess();
              } else {
                // Only count credential/PIN failures toward lockout (not pure network errors).
                PinAttemptStatus updatedStatus = localStatus;
                if (res.code != 'network') {
                  updatedStatus = await _service.recordFailedAttempt();
                  localStatus = updatedStatus;
                  if (mounted) {
                    setState(() => _attemptStatus = updatedStatus);
                    _syncLockoutTimer(updatedStatus.isLocked);
                  }
                }

                pinController.clear();

                String errMsg;
                if (updatedStatus.isLocked) {
                  final wait = EasyStaffLoginService.formatLockoutRemaining(
                    updatedStatus.remainingLockout ??
                        EasyStaffLoginService.lockoutDuration,
                  );
                  errMsg =
                      'Maximum attempts (${EasyStaffLoginService.maxPinAttempts}) reached. Please wait $wait before trying again.';
                } else if (res.code == 'network') {
                  errMsg = res.message;
                } else {
                  errMsg =
                      '${res.message} (${updatedStatus.remainingAttempts} ${updatedStatus.remainingAttempts == 1 ? 'attempt' : 'attempts'} left)';
                }

                if (dialogContext.mounted) {
                  setDialogState(() {
                    isSubmitting = false;
                    dialogError = errMsg;
                  });
                  if (!updatedStatus.isLocked) {
                    pinFocusNode.requestFocus();
                  }
                }
              }
            }

            return DialogTemplate(
              theme: widget.theme,
              title: 'Enter Staff PIN',
              message: 'Sign in as ${staff.fullName}',
              actionButtonText: isSubmitting ? 'Signing in...' : 'Login',
              cancelText: 'Cancel',
              showMainBottomActionButton: !localStatus.isLocked,
              action: submitPin,
              cancelAction: () {
                if (mounted) {
                  setState(() => _selectedUsername = null);
                }
                Navigator.of(dialogContext).pop();
              },
              widget: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSubmitting) ...[
                      LinearProgressIndicator(
                        color: widget.theme.lightModeColor.prColor200,
                        backgroundColor: Colors.grey.shade200,
                      ),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: widget
                                .theme
                                .lightModeColor
                                .prColor200
                                .withValues(alpha: 0.14),
                            child: Text(
                              staff.initials,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: widget.theme.lightModeColor.prColor200,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  staff.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize:
                                        widget.theme.mobileTexts.b2.fontSize,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade900,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  staff.role,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize:
                                        widget.theme.mobileTexts.b4.fontSize,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (!localStatus.isLocked)
                      PinCodeWidget(
                        controller: pinController,
                        focusNode: pinFocusNode,
                        hideText: true,
                        length: 4,
                        focus: true,
                        action: submitPin,
                      ),
                    if (dialogError != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: Colors.red.shade700,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: TextStyle(
                                  fontSize:
                                      widget.theme.mobileTexts.b4.fontSize,
                                  color: Colors.red.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    pinController.dispose();
    pinFocusNode.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final isLocked = _attemptStatus.isLocked;
    final remainingStr =
        _attemptStatus.remainingLockout != null
            ? EasyStaffLoginService.formatLockoutRemaining(
              _attemptStatus.remainingLockout!,
            )
            : '15m 00s';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select Staff to Login',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b2.fontSize,
                      fontWeight: FontWeight.bold,
                      color: theme.lightModeColor.shadesColorBlack,
                    ),
                  ),
                  if (_shopName != null && _shopName!.isNotEmpty)
                    Text(
                      _fromCache ? '$_shopName (Offline)' : _shopName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Refresh staff list',
              onPressed: _isLoading ? null : _loadStaffs,
              icon: Icon(
                Icons.refresh_rounded,
                size: 20,
                color: Colors.grey.shade700,
              ),
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(),
            ),
            const SizedBox(width: 6),
            TextButton(
              onPressed: widget.onSwitchToManual,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Use Username',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.bold,
                  color: theme.lightModeColor.secColor100,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (isLocked) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.lock_clock_outlined,
                  size: 18,
                  color: Colors.red.shade700,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Too many failed PIN attempts. Try again in $remainingStr.',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_isLoading)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: theme.lightModeColor.prColor200,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Loading staffs...',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          )
        else if (_errorMessage != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _errorMessage!,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.red.shade800,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _loadStaffs,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Retry'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          )
        else if (_staffs.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.people_outline_rounded,
                  size: 28,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 6),
                Text(
                  'No PIN staff accounts found for this shop.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _staffs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final staff = _staffs[index];
                return Opacity(
                  opacity: isLocked ? 0.5 : 1.0,
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      mouseCursor:
                          isLocked
                              ? SystemMouseCursors.forbidden
                              : SystemMouseCursors.click,
                      onTap: isLocked ? null : () => _onStaffTap(staff),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: theme
                                  .lightModeColor
                                  .prColor200
                                  .withValues(alpha: 0.12),
                              child: Text(
                                staff.initials,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: theme.lightModeColor.prColor200,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    staff.fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b3.fontSize,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade900,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      staff.role,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: theme.mobileTexts.b5.fontSize,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: Colors.grey.shade500,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
