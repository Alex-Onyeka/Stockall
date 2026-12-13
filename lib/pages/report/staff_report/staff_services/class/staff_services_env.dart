import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/local_database/sub_staff/sub_staff_func.dart';
import 'package:stockall/local_database/shop_owner/shop_owner_func.dart';
import 'package:stockall/local_database/users/user_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/report_period_loader.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/class/staff_report_table_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/components/staff_report_table_view.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_logic.dart';

/// What Services by Staff reads from the app. [StaffServicesEnv.live]
/// uses the providers; tests pass their own, since the providers need
/// Supabase.
class StaffServicesEnv {
  final StaffReportAccess Function(BuildContext context) access;
  final StaffServicesSource Function() source;

  /// Loads the period's sales, and the sales of any date with an
  /// appointment in it.
  final Future<void> Function(
    BuildContext context, {
    required bool refreshFromStore,
    required ReceiptsReportPeriod period,
  })
  load;

  /// Subscribes the view to the providers it reads.
  final void Function(BuildContext context) listen;
  final String Function(BuildContext context, num amount) money;
  final String Function(String statusKey, String serviceUuid) statusLabel;

  const StaffServicesEnv({
    required this.access,
    required this.source,
    required this.load,
    required this.listen,
    required this.money,
    required this.statusLabel,
  });

  factory StaffServicesEnv.live() {
    final report = StaffReportEnv.live();
    return StaffServicesEnv(
      access: report.access,
      money: report.money,
      source:
          () => StaffServicesSource(
            receipts: returnReceiptProviderSingle().receipts,
            invoices: returnInvoicesProvider().invoicesMain,
            staffNames: _staffNames(),
            shopId: shopSingle()?.shopId,
          ),
      load: _load,
      listen: (context) {
        returnReceiptProvider(context);
        returnInvoicesProvider(context: context);
        returnServicesProvider(context: context);
        returnSubStaffProvider(context: context);
        returnUserProvider(context);
        returnDepartmentProvider(context: context);
        shop(context);
      },
      statusLabel:
          (key, serviceUuid) =>
              serviceStatusDefinition(key, serviceUuid).label,
    );
  }

  static Map<String, String> _staffNames() {
    final users = returnUserProviderSingle();
    final staff = users.usersMain;
    final owner =
        returnShopProvider().shopOwnerUser ??
        ShopOwnerFunc().getShopOwnerUser()?.shopOwner;
    return {
      for (final person in SubStaffFunc().getSubStaffs())
        if ((person.staffName ?? '').trim().isNotEmpty)
          '${ServiceStaffType.subStaff.value}:${person.uuid}':
              person.staffName!.trim(),
      for (final user in [
        if (owner != null) owner,
        ...staff.isNotEmpty ? staff : UserFunc().getUsers(),
      ])
        if (user.name.trim().isNotEmpty)
          '${ServiceStaffType.realUser.value}:${user.userId}':
              StaffReportRow.nameOf(user),
    };
  }

  static Future<void> _load(
    BuildContext context, {
    required bool refreshFromStore,
    required ReceiptsReportPeriod period,
  }) async {
    final sid = shopSingle()?.shopId;
    if (sid == null) return;
    await loadReceiptsForReportPeriod(
      context,
      period: period,
      refreshFromStore: refreshFromStore,
    );
    final invoices = returnInvoicesProvider();
    if (!refreshFromStore && invoices.invoicesMain.isEmpty) {
      await invoices.loadInvoicesOffline(sid);
    }
    if (refreshFromStore || !period.isAllTime) {
      await invoices.loadInvoices(
        sid,
        startDate: period.start,
        endDate: period.end ?? period.start,
        fetchAll: period.isAllTime,
        forceRefresh: refreshFromStore,
      );
    }
    final from = period.start;
    if (from != null) {
      await returnServicesProvider().loadAppointments(
        from: from,
        to: period.end ?? from,
      );
    }
  }
}
