import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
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
  return authorization(authorized: Authorizations().openCloseBusiness) ||
      authorization(authorized: Authorizations().manageShop);
}

/// Checks whether the current user can configure business session settings.
bool canUserManageBusinessSessionSettings() {
  return authorization(authorized: Authorizations().manageShop);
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
  final targetName =
      (departmentName != null && departmentName.trim().isNotEmpty)
          ? departmentName
          : 'Main Shop';
  final canOpen = canUserOpenCloseBusiness();
  final recordLabel = BusinessSessionRecordTypes.labelFor(recordType);

  if (!context.mounted) return false;
  final opened = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.lock_clock_rounded,
              color: Colors.red.shade600,
            ),
            const SizedBox(width: 8),
            const Expanded(child: Text('Business is Closed')),
          ],
        ),
        content: Text(
          canOpen
              ? '$targetName is currently closed. You must open business before recording $recordLabel.'
              : '$targetName is currently closed. Ask an authorized manager or admin to open business before recording $recordLabel.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(canOpen ? 'Cancel' : 'OK'),
          ),
          if (canOpen && shop?.shopId != null)
            ElevatedButton.icon(
              onPressed: () async {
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
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Open Business'),
            ),
        ],
      );
    },
  );

  return opened == true;
}
