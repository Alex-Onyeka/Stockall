import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/expenses_report/expenses_report_table/expenses_report_table_page.dart';
import 'package:stockall/pages/report/general_report/class/general_report_departments_logic.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/bookings_report_main_page.dart';
import 'package:stockall/pages/report/invoice_report/invoice_report_table/invoice_report_table_page.dart';
import 'package:stockall/pages/report/order_report/order_report_table/order_report_table_page.dart';
import 'package:stockall/pages/report/production_report/production_records_table/production_records_table_page.dart';
import 'package:stockall/pages/report/production_report/usage_records_table/usage_records_table_page.dart';
import 'package:stockall/pages/report/purchase_report/purchase_report_table/class/purchase_report_table_logic.dart';
import 'package:stockall/pages/report/purchase_report/purchase_report_table/components/purchase_report_table_view.dart';
import 'package:stockall/pages/report/purchase_report/purchase_report_table/purchase_report_table_page.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/receipts_report_main_page.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/expenses_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/production_folder/materials_usage_provider.dart';
import 'package:stockall/providers/production_folder/production_record_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/report_access.dart';

class GeneralReportDepartmentsSection extends StatelessWidget {
  final ReceiptsReportPeriod period;
  final List<BusinessSession>? closedSessions;

  const GeneralReportDepartmentsSection({
    super.key,
    required this.period,
    this.closedSessions,
  });

  static List<GeneralReportDeptSummary> buildLiveSummaries(
    BuildContext context, {
    required ReceiptsReportPeriod period,
    List<BusinessSession>? closedSessions,
    bool listen = true,
  }) {
    final shop =
        listen
            ? context.watch<ShopProvider>().userShop()
            : returnShopProvider().userShop();
    if (shop == null) return [];

    final deptProvider =
        listen
            ? context.watch<DepartmentProvider>()
            : returnDepartmentProvider();
    final receipts =
        listen
            ? context.watch<ReceiptsProvider>().receipts
            : returnReceiptProviderSingle().receipts;
    final invoices =
        listen
            ? context.watch<InvoicesProvider>().invoicesMain
            : returnInvoicesProvider().invoicesMain;
    final orders =
        listen
            ? context.watch<OrdersProvider>().orders
            : returnOrdersProvider().orders;
    final expenses =
        listen
            ? context.watch<ExpensesProvider>().expensesMain
            : returnExpensesProviderSingle().expensesMain;
    final purchaseEnv = PurchaseReportEnv.live();
    if (listen) purchaseEnv.listen(context);
    final purchaseRows = PurchaseReportRowBuilder.buildAll(
      purchases: purchaseEnv.purchases(),
      pendingDeletedUuids: purchaseEnv.pendingDeletedUuids(),
    );
    final bookings =
        listen
            ? context.watch<BookingRecordsProvider>().bookings()
            : returnBookingRecordsProvider().bookings();
    final productions =
        listen
            ? context.watch<ProductionRecordsProvider>().productionRecords
            : returnProductionRecordsProvider().productionRecords;
    final materialUsages =
        listen
            ? context.watch<MaterialsUsageProvider>().productionMaterialsUsage
            : returnMaterialsUsageProvider().productionMaterialsUsage;

    return GeneralReportDepartmentsBuilder.build(
      manageDepartments: shop.manageDepartments == true,
      canViewAllDepartments: authorization(
        authorized: Authorizations().viewAllDepartments,
      ),
      currentDepartment: deptProvider.currentDepartment(),
      departments: deptProvider.departments,
      period: period,
      closingTime: shop.closeSaleTime,
      closedSessions: closedSessions,
      perDepartmentSessions: shop.isPerDepartmentSessions,
      receipts: receipts,
      invoices: invoices,
      orders: orders,
      expenses: expenses,
      purchaseRows: purchaseRows,
      bookings: bookings,
      productions: productions,
      materialUsages: materialUsages,
      showInvoices: SalesAuthAction().invoiceManagementAction(context: context),
      showOrders: SalesAuthAction().manageOrdersAction(context: context),
      showHotel: shop.manageHotel == true,
      showProduction: shop.manageProductions == true,
    );
  }

  void _openPage(BuildContext context, Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReportLink(page)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shop = context.watch<ShopProvider>().userShop();
    if (shop == null) return const SizedBox.shrink();

    final manageDepts = shop.manageDepartments == true;
    final showInvoices = SalesAuthAction().invoiceManagementAction(
      context: context,
    );
    final showOrders = SalesAuthAction().manageOrdersAction(context: context);
    final showHotel = shop.manageHotel == true;
    final showProduction = shop.manageProductions == true;

    final summaries = buildLiveSummaries(
      context,
      period: period,
      closedSessions: closedSessions,
      listen: true,
    );

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            manageDepts ? 'Department Breakdown' : 'Shop Activity Summary',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: theme.mobileTexts.b2.fontSize,
              color: theme.lightModeColor.shadesColorBlack,
            ),
          ),
          const SizedBox(height: 10),
          ...summaries.map(
            (m) => Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: theme.mobileTexts.b2.fontSize,
                      color: theme.lightModeColor.prColor300,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _metricTile(
                        context,
                        theme,
                        label: 'Sales',
                        count: m.salesCount,
                        amount: m.salesTotal,
                        onTap:
                            () => _openPage(
                              context,
                              ReceiptsReportMainPage(initialPeriod: period),
                            ),
                      ),
                      if (showInvoices)
                        _metricTile(
                          context,
                          theme,
                          label: 'Invoices',
                          count: m.invoicesCount,
                          amount: m.invoicesTotal,
                          onTap:
                              () => _openPage(
                                context,
                                const InvoiceReportTablePage(),
                              ),
                        ),
                      if (showOrders)
                        _metricTile(
                          context,
                          theme,
                          label: 'Orders',
                          count: m.ordersCount,
                          onTap:
                              () => _openPage(
                                context,
                                OrderReportTablePage(initialPeriod: period),
                              ),
                        ),
                      _metricTile(
                        context,
                        theme,
                        label: 'Expenses',
                        count: m.expensesCount,
                        amount: m.expensesTotal,
                        onTap:
                            () => _openPage(
                              context,
                              ExpensesReportTablePage(
                                initialPeriod: period,
                                initialIncludeStockPurchases: false,
                              ),
                            ),
                      ),
                      _metricTile(
                        context,
                        theme,
                        label: 'Purchases',
                        count: m.purchasesCount,
                        amount: m.purchasesTotal,
                        onTap:
                            () => _openPage(
                              context,
                              PurchaseReportTablePage(initialPeriod: period),
                            ),
                      ),
                      if (showHotel)
                        _metricTile(
                          context,
                          theme,
                          label: 'Bookings',
                          count: m.bookingsCount,
                          amount: m.bookingsTotal,
                          onTap:
                              () => _openPage(
                                context,
                                const BookingsReportMainPage(),
                              ),
                        ),
                      if (showProduction) ...[
                        _metricTile(
                          context,
                          theme,
                          label: 'Productions',
                          count: m.productionsCount,
                          onTap:
                              () => _openPage(
                                context,
                                ProductionRecordsTablePage(
                                  initialPeriod: period,
                                ),
                              ),
                        ),
                        _metricTile(
                          context,
                          theme,
                          label: 'Material Usages',
                          count: m.materialUsagesCount,
                          onTap:
                              () => _openPage(
                                context,
                                UsageRecordsTablePage(initialPeriod: period),
                              ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricTile(
    BuildContext context,
    ThemeProvider theme, {
    required String label,
    required int count,
    double? amount,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        mouseCursor:
            onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
        child: Container(
          constraints: const BoxConstraints(minWidth: 135),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 10,
                      color: Colors.grey.shade500,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                amount != null
                    ? '${formatMoneyBig(amount: amount, context: context)} ($count)'
                    : '$count',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: theme.mobileTexts.b3.fontSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
