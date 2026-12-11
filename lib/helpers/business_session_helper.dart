import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

/// Matches a record to a [BusinessSession] using explicit [recordSessionUuid]
/// when present, or falls back to the session's [openedAt]..[closedAt] window.
bool sessionMatchesRecord({
  required BusinessSession session,
  required String? recordSessionUuid,
  required DateTime? recordCreatedAt,
}) {
  if (recordSessionUuid != null && recordSessionUuid.isNotEmpty) {
    return recordSessionUuid == session.uuid;
  }
  if (recordCreatedAt == null) return false;
  if (recordCreatedAt.isBefore(session.openedAt)) return false;
  if (session.closedAt != null && !recordCreatedAt.isBefore(session.closedAt!)) {
    return false;
  }
  return true;
}

/// Checks whether the current user can open/close business sessions.
bool canUserOpenCloseBusiness() {
  return authorization(authorized: Authorizations().openCloseBusiness);
}

/// Checks whether the current user can configure business session settings.
bool canUserManageBusinessSessionSettings() {
  return authorization(
    authorized: Authorizations().manageBusinessSessionSettings,
  );
}

/// Checks whether the current user can access a session/scope for [departmentUuid]
/// (`null` = No Department / Main Shop).
bool canUserAccessSessionDepartment(String? departmentUuid) {
  final shop = returnShopProvider().userShop();
  final perDept = shop?.isPerDepartmentSessions == true;
  if (!perDept) {
    return departmentUuid == null || departmentUuid.isEmpty;
  }
  final deptProvider = returnDepartmentProvider();
  if (deptProvider.canUserViewAllDepartments()) {
    return true;
  }
  if (deptProvider.isUnassignedStaff()) {
    return departmentUuid == null || departmentUuid.isEmpty;
  }
  if (departmentUuid == null || departmentUuid.isEmpty) {
    return false;
  }
  final allowed = currentUser().departmentUuids;
  return allowed != null && allowed.contains(departmentUuid);
}

/// Display label for sessions/scopes without a department (`departmentUuid == null`):
/// returns `'No Department'` when `manageDepartments == true`, or `'Main Shop'` otherwise.
String sessionScopeDisplayName({
  String? departmentUuid,
  String? departmentName,
  bool? manageDepartments,
}) {
  final hasDept = departmentUuid != null && departmentUuid.trim().isNotEmpty;
  if (hasDept) {
    return (departmentName != null && departmentName.trim().isNotEmpty)
        ? departmentName
        : 'Department';
  }
  final enabled =
      manageDepartments ??
      (returnShopProvider().userShop()?.isPerDepartmentSessions == true);
  return enabled ? 'No Department' : 'Main Shop';
}

/// Ensures business is open for [recordType] in [departmentUuid] before
/// creating a record. If closed, shows a clear dialog (with an "Open Business"
/// action for authorized roles) and returns `true` only if business is open.
Future<bool> ensureBusinessOpenForRecord(
  BuildContext context, {
  required String recordType,
  String? departmentUuid,
  String? departmentName,
}) async {
  final sessionProvider = returnBusinessSessionProviderSingle();
  if (sessionProvider.canCreateRecord(recordType, departmentUuid)) {
    return true;
  }

  final shop = returnShopProvider().userShop();
  final targetName = sessionScopeDisplayName(
    departmentUuid: departmentUuid,
    departmentName: departmentName,
    manageDepartments: shop?.manageDepartments,
  );
  final canOpen = canUserOpenCloseBusiness();
  final recordLabel = BusinessSessionRecordTypes.labelFor(recordType);

  if (!context.mounted) return false;
  final theme = returnTheme(context, listen: false);
  final canOpenNow = canOpen && shop?.shopId != null;
  final opened = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return DialogTemplate(
        theme: theme,
        title: 'Business is Closed',
        message:
            canOpenNow
                ? '$targetName is currently closed. Open business to continue recording $recordLabel.'
                : '$targetName is currently closed. Ask an authorized manager or admin to open business before recording $recordLabel.',
        showMainBottomActionButton: canOpenNow,
        actionButtonText: 'Open Business',
        cancelText: canOpenNow ? 'Cancel' : 'Close',
        cancelAction: () => Navigator.of(dialogContext).pop(false),
        action: () async {
          if (!canOpenNow) return;
          await sessionProvider.openSession(
            shopId: shop!.shopId!,
            departmentUuid: departmentUuid,
            departmentName: targetName,
            openMode: BusinessOpenRule.manual,
          );
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop(true);
          }
        },
        widget: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.red.shade100, width: 1.5),
              ),
              child: Icon(
                Icons.lock_clock_rounded,
                size: 28,
                color: Colors.red.shade600,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  _sessionInfoRow(
                    icon: Icons.storefront_outlined,
                    label: 'Location',
                    value: targetName,
                    fontSize: theme.mobileTexts.b4.fontSize,
                  ),
                  const SizedBox(height: 8),
                  _sessionInfoRow(
                    icon: Icons.receipt_long_outlined,
                    label: 'Action',
                    value: recordLabel,
                    fontSize: theme.mobileTexts.b4.fontSize,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: Colors.red.shade500,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Status',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Text(
                          'Closed',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b5.fontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  return opened == true;
}

Widget _sessionInfoRow({
  required IconData icon,
  required String label,
  required String value,
  required double fontSize,
}) {
  return Row(
    children: [
      Icon(icon, size: 15, color: Colors.grey.shade600),
      const SizedBox(width: 8),
      Text(
        label,
        style: TextStyle(
          fontSize: fontSize,
          color: Colors.grey.shade600,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.right,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ),
    ],
  );
}
