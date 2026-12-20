import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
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

/// Whether a record that has a department belongs to [session], its scope
/// included (session reports, the closed-session summary).
///
/// A record stamped with a session uuid belongs to that session only,
/// whatever its department: the scope was decided when it was stamped.
/// An unstamped record (made before stamping, or while nothing was open)
/// falls back to the session's time window, within its scope: a session
/// with a department takes that department's records; a session without
/// one takes every department's when sessions are shop-wide
/// ([perDepartmentSessions] false), and only records without a
/// department when they are per department.
bool sessionScopeMatchesRecord({
  required BusinessSession session,
  required String? recordSessionUuid,
  required DateTime? recordCreatedAt,
  required String? recordDepartmentUuid,
  required bool perDepartmentSessions,
}) {
  if (recordSessionUuid != null && recordSessionUuid.isNotEmpty) {
    return recordSessionUuid == session.uuid;
  }
  final sDept = session.departmentUuid;
  final sEmpty = sDept == null || sDept.trim().isEmpty;
  final rEmpty =
      recordDepartmentUuid == null || recordDepartmentUuid.trim().isEmpty;
  final scopeMatches =
      sEmpty
          ? (!perDepartmentSessions || rEmpty)
          : sDept.trim() == recordDepartmentUuid?.trim();
  if (!scopeMatches) return false;
  return sessionMatchesRecord(
    session: session,
    recordSessionUuid: null,
    recordCreatedAt: recordCreatedAt,
  );
}

/// The scope key of a department for Open & Close: '' for no department,
/// and for every department when sessions are shop-wide.
String sessionScopeKey(
  String? departmentUuid, {
  required bool perDepartmentSessions,
}) {
  if (!perDepartmentSessions) return '';
  if (departmentUuid == null || departmentUuid.trim().isEmpty) return '';
  return departmentUuid.trim();
}

/// A cart on this device with lines, that stops a session closing.
class LocalOpenCart {
  final TempMainCart mainCart;
  final TempCart cart;

  /// The department it counts under: its own, or (when it has none) the
  /// one its checkout would use.
  final String? departmentUuid;
  final String? departmentName;

  const LocalOpenCart({
    required this.mainCart,
    required this.cart,
    required this.departmentUuid,
    required this.departmentName,
  });

  String? get bookingUuid => mainCart.bookingUuid;
}

/// This device's carts with lines (Make Sales' [mainCarts] and the
/// bookings' New Order and Order Service [bookingCarts]) in the scope of
/// the sessions being closed ([targets]). A cart without a department
/// counts under the department its checkout would use: the device's
/// current department ([currentDepartmentUuid], as
/// SalesProvider.departmentUuid() falls back to it). With shop-wide
/// sessions every cart counts.
List<LocalOpenCart> localOpenCartsBlockingClose({
  required Iterable<BusinessSession> targets,
  required Iterable<TempMainCart> mainCarts,
  required Iterable<TempMainCart> bookingCarts,
  required bool perDepartmentSessions,
  String? currentDepartmentUuid,
  String? currentDepartmentName,
}) {
  final targetKeys = {
    for (final s in targets)
      sessionScopeKey(
        s.departmentUuid,
        perDepartmentSessions: perDepartmentSessions,
      ),
  };
  final found = <LocalOpenCart>[];
  for (final mainCart in [...mainCarts, ...bookingCarts]) {
    for (final cart in mainCart.cartQueue) {
      if (cart.getCartItems().isEmpty) continue;
      final own = cart.departmentUuid;
      final hasOwn = own != null && own.trim().isNotEmpty;
      final deptUuid = hasOwn ? own : currentDepartmentUuid;
      final deptName = hasOwn ? cart.departmentName : currentDepartmentName;
      final key = sessionScopeKey(
        deptUuid,
        perDepartmentSessions: perDepartmentSessions,
      );
      if (!targetKeys.contains(key)) continue;
      found.add(
        LocalOpenCart(
          mainCart: mainCart,
          cart: cart,
          departmentUuid: deptUuid,
          departmentName: deptName,
        ),
      );
    }
  }
  return found;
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
    // "Work Outside Department" staff may use the No Department scope.
    return deptProvider.canWorkOutsideDepartment();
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
  final perDept = shop?.isPerDepartmentSessions == true;
  final effectiveDeptUuid = perDept ? departmentUuid : null;
  final targetName = sessionScopeDisplayName(
    departmentUuid: effectiveDeptUuid,
    departmentName: perDept ? departmentName : null,
    manageDepartments: perDept,
  );
  bool canOpenDept = canUserOpenCloseBusiness();
  if (canOpenDept && perDept && effectiveDeptUuid != null && effectiveDeptUuid.isNotEmpty) {
    final userDepts = currentUser().departmentUuids ?? const <String>[];
    if (userDepts.isNotEmpty && !userDepts.contains(effectiveDeptUuid)) {
      canOpenDept = false;
    }
  }
  final canOpen = canOpenDept;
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
            departmentUuid: effectiveDeptUuid,
            departmentName: targetName,
            openMode: BusinessOpenRule.manual,
          );
          final opened = sessionProvider.canCreateRecord(
            recordType,
            effectiveDeptUuid,
          );
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop(opened);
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
