import 'package:flutter/material.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/report_auth.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/production_report/class/production_report_hub_logic.dart';

// Who sees which report. The Reports page's tiles, the report pages and
// the links to them all ask here, so they agree.
//
// - A tile needs the report's permission, and the shop settings and
//   plan it always needed: reportTileVisible.
// - A page needs the report's permission, or to be opened from a link
//   on a page the user already has: canOpenReport and ReportLink.

/// The reports, one per permission rule. [sales] is the Sales Report
/// hub; its receipts and item sales pages have their own permissions.
enum ReportId {
  general,
  sessions,
  items,
  hotel,
  services,
  storage,
  production,
  sales,
  receiptSales,
  itemSales,
  invoices,
  orders,
  purchases,
  suppliers,
  customers,
  staff,
  expenses,
  eventsLog,
  errorLog,
}

/// Any one of these permissions opens [report].
List<String> reportPermissions(ReportId report) {
  final a = Authorizations();
  return switch (report) {
    ReportId.general => [a.viewGeneralReport],
    ReportId.sessions => [a.viewBusinessSessionsReport],
    ReportId.items => [a.viewItemsReport],
    ReportId.hotel => [a.viewHotelReport],
    ReportId.services => [a.viewServicesReport],
    ReportId.storage => [a.viewStorageReport],
    ReportId.production => [a.viewProductionReport],
    ReportId.sales => [a.viewReceiptSalesReport, a.viewItemSalesReport],
    ReportId.receiptSales => [a.viewReceiptSalesReport],
    ReportId.itemSales => [a.viewItemSalesReport],
    ReportId.invoices => [a.viewInvoiceSalesReport],
    ReportId.orders => [a.viewOrderReport],
    ReportId.purchases => [a.viewPurchaseReport],
    ReportId.suppliers => [a.viewSupplierReport],
    ReportId.customers => [a.viewCustomerReport],
    ReportId.staff => [a.viewStaffReport],
    ReportId.expenses => [a.viewExpensesReport],
    ReportId.eventsLog => [a.viewEventsLog],
    ReportId.errorLog => [a.viewErrorLog],
  };
}

/// Whether the signed-in user has [report]'s permission.
bool canSeeReport(ReportId report) =>
    reportPermissions(report).any((p) => authorization(authorized: p));

/// Whether the Reports page shows [report]'s tile.
bool reportTileVisible(BuildContext context, ReportId report) {
  if (!canSeeReport(report)) return false;
  return switch (report) {
    ReportId.sessions =>
      returnShopProvider().userShop()?.isBusinessSessionsEnabled == true,
    ReportId.hotel => returnShopProvider(context: context).isHotelOn(),
    ReportId.services => returnShopProvider(context: context).isServicesOn(),
    ReportId.storage => shop(context)?.manageInventoryStorage == true,
    ReportId.production => ProductionReportHub.tileVisible(
      manageProductions: shop(context)?.manageProductions == true,
      planAllowsProductions: GeneralSettingsAuthAction().manageProductions(
        context: null,
      ),
      canViewReport: true,
    ),
    ReportId.orders => SalesAuthAction().manageOrdersAction(context: context),
    ReportId.expenses => ReportAuthAction().viewExpensesReportAction(
      context: context,
    ),
    _ => true,
  };
}

/// Whether the Reports page has anything for this user. The buttons to
/// it hide when it doesn't.
bool canSeeAnyReport(BuildContext context) =>
    ReportId.values.any((report) => reportTileVisible(context, report));

/// Whether [report]'s page opens here: the user has its permission, or
/// came from a [ReportLink].
bool canOpenReport(BuildContext context, ReportId report) =>
    canSeeReport(report) ||
    context.getInheritedWidgetOfExactType<ReportLink>() != null;

/// Wraps a report page opened from a link on another page, for example
/// General Report to Expenses. Whoever can open that page can use its
/// links, without the linked report's own permission.
class ReportLink extends InheritedWidget {
  const ReportLink(Widget page, {super.key}) : super(child: page);

  @override
  bool updateShouldNotify(ReportLink oldWidget) => false;
}

/// Shown in place of a report page the user can't open.
class ReportAccessDenied extends StatelessWidget {
  const ReportAccessDenied({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: EmptyWidgetDisplayOnly(
        title: 'No Access',
        subText: 'You don\'t have access to this report.',
        icon: Icons.lock_outline,
        theme: returnTheme(context),
        height: 30,
      ),
    );
  }
}
