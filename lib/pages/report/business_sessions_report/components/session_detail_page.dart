import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/business_sessions_report/class/session_report_logic.dart';
import 'package:stockall/pages/report/components/export/report_export_button.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/components/voided_cart_items_section.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/customer_account_receipts_provider.dart';
import 'package:stockall/providers/drafts_provider.dart';
import 'package:stockall/providers/expenses_provider.dart';
import 'package:stockall/providers/inventory_updates_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/production_folder/materials_item_history_provider.dart';
import 'package:stockall/providers/production_folder/materials_usage_provider.dart';
import 'package:stockall/providers/production_folder/production_item_history_provider.dart';
import 'package:stockall/providers/production_folder/production_record_provider.dart';
import 'package:stockall/providers/purchase_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/services/report_access.dart';

class SessionDetailReportPage extends StatefulWidget {
  final BusinessSession session;

  const SessionDetailReportPage({super.key, required this.session});

  @override
  State<SessionDetailReportPage> createState() =>
      _SessionDetailReportPageState();
}

class _SessionDetailReportPageState extends State<SessionDetailReportPage> {
  final Set<String> _expandedSections = {'sales', 'invoices', 'expenses'};

  String _formatDateTime(DateTime dt) =>
      DateFormat('MMM d, yyyy • h:mm a').format(dt.toLocal());

  String _formatShortTime(DateTime dt) =>
      DateFormat('MMM d • h:mm a').format(dt.toLocal());

  // Shop-wide sessions take every department's records (as
  // SessionReportBuilder.buildRows).
  bool _matchesRecord(
    String? recordSessionUuid,
    DateTime? recordCreatedAt,
    String? recordDeptUuid,
  ) {
    return sessionScopeMatchesRecord(
      session: widget.session,
      recordSessionUuid: recordSessionUuid,
      recordCreatedAt: recordCreatedAt?.toLocal(),
      recordDepartmentUuid: recordDeptUuid,
      perDepartmentSessions:
          returnShopProvider().userShop()?.isPerDepartmentSessions == true,
    );
  }

  bool _matchesNoDeptModel(
    String? recordSessionUuid,
    DateTime? recordCreatedAt,
  ) {
    final s = widget.session;
    if (recordSessionUuid != null && recordSessionUuid.isNotEmpty) {
      return recordSessionUuid == s.uuid;
    }
    final sDept = s.departmentUuid;
    if (sDept != null && sDept.isNotEmpty) return false;
    return sessionMatchesRecord(
      session: s,
      recordSessionUuid: null,
      recordCreatedAt: recordCreatedAt?.toLocal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.sessions)) {
      return const ReportAccessDenied();
    }
    final theme = returnTheme(context);
    final shop = context.watch<ShopProvider>().userShop();
    final s = widget.session;
    final currency = currencySymbol(context: context);
    final fmt = NumberFormat('#,##0.##');
    final isOpen = s.status == BusinessSessionStatus.open;
    final duration = (s.closedAt ?? DateTime.now()).difference(s.openedAt);
    final durationLabel = SessionReportBuilder.formatDuration(
      duration.isNegative ? Duration.zero : duration,
    );
    final scopeTitle = sessionScopeDisplayName(
      departmentUuid: s.departmentUuid,
      departmentName: s.departmentName,
      manageDepartments: shop?.manageDepartments,
    );

    final receipts =
        context
            .watch<ReceiptsProvider>()
            .receipts
            .where(
              (r) => _matchesRecord(
                r.sessionUuid,
                r.createdAt,
                r.departmentUuidNew ?? r.departmentUuid?.toString(),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final invoices =
        context
            .watch<InvoicesProvider>()
            .invoicesMain
            .where(
              (i) => _matchesRecord(
                i.sessionUuid,
                i.createdAt,
                i.departmentUuidNew ?? i.departmentUuid?.toString(),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final voidedItems = extractVoidedCartItems(
      receipts,
      invoices: invoices,
    );
    final voidedItemsTotal = voidedItems.fold<double>(
      0.0,
      (sum, e) => sum + e.amount,
    );

    final allOrders =
        context
            .watch<OrdersProvider>()
            .orders
            .where(
              (o) => _matchesRecord(o.sessionUuid, o.createdAt, o.departmentUuid),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final orders = allOrders.where((o) => o.bookingUuid == null).toList();
    final bookingOrders =
        allOrders.where((o) => o.bookingUuid != null).toList();

    final expenses =
        context
            .watch<ExpensesProvider>()
            .expensesMain
            .where(
              (e) =>
                  !e.isStockPurchase &&
                  _matchesRecord(
                    e.sessionUuid,
                    e.createdDate,
                    e.departmentUuid,
                  ),
            )
            .toList();

    final purchases =
        context
            .watch<PurchaseProvider>()
            .purchases
            .where(
              (p) => _matchesRecord(p.sessionUuid, p.createdAt, p.departmentUuid),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final bookings =
        context
            .watch<BookingRecordsProvider>()
            .bookings()
            .where(
              (b) => _matchesRecord(b.sessionUuid, b.createdAt, b.departmentUuid),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final drafts =
        context
            .watch<DraftsProvider>()
            .drafts
            .where(
              (d) => _matchesRecord(d.sessionUuid, d.createdAt, d.departmentUuid),
            )
            .toList();

    final customerReceipts =
        context
            .watch<CustomerAccountReceiptsProvider>()
            .customerAccountReceipts
            .where(
              (c) => _matchesNoDeptModel(c.sessionUuid, c.createdAt),
            )
            .toList();

    final inventoryUpdates =
        context
            .watch<InventoryUpdatesProvider>()
            .inventoryUpdates
            .where(
              (u) => _matchesRecord(u.sessionUuid, u.createdAt, u.departmentUuid),
            )
            .toList();

    final productions =
        context
            .watch<ProductionRecordsProvider>()
            .productionRecords
            .where(
              (p) => _matchesRecord(p.sessionUuid, p.createdAt, p.departmentId),
            )
            .toList();

    final materialUsages =
        context
            .watch<MaterialsUsageProvider>()
            .productionMaterialsUsage
            .where(
              (m) => _matchesRecord(m.sessionUuid, m.createdAt, m.departmentUuid),
            )
            .toList();

    final materialUpdates =
        context
            .watch<MaterialsItemHistoryProvider>()
            .materialsItemHistories
            .where(
              (h) => _matchesNoDeptModel(h.sessionUuid, h.createdAt),
            )
            .toList();

    final prodItemUpdates =
        context
            .watch<ProductionItemHistoryProvider>()
            .productionItemHistories
            .where(
              (h) => _matchesNoDeptModel(h.sessionUuid, h.createdAt),
            )
            .toList();

    final salesRevenue = receipts.fold<double>(
      0,
      (sum, r) => sum + r.getTotalRevenue(),
    );
    final invoicesTotal = invoices.fold<double>(
      0,
      (sum, i) => sum + i.getTotalMainRevenueInvoice(),
    );
    final ordersTotal = orders.fold<double>(0, (sum, o) => sum + (o.total ?? 0));
    final bookingOrdersTotal = bookingOrders.fold<double>(
      0,
      (sum, o) => sum + (o.total ?? 0),
    );
    final expensesTotal = expenses.fold<double>(0, (sum, e) => sum + e.amount);
    final purchasesTotal = purchases.fold<double>(
      0,
      (sum, p) => sum + (p.total ?? 0),
    );
    // Cancelled and no-show bookings count what they kept.
    final bookingsTotal = bookings.fold<double>(
      0,
      (sum, b) => sum + bookingSessionAmount(b),
    );
    final productionsCost = productions.fold<double>(
      0,
      (sum, p) => sum + p.getTotalCost(),
    );
    final usagesCost = materialUsages.fold<double>(
      0,
      (sum, u) => sum + u.getTotalCost(),
    );
    final netCashFlow = salesRevenue - expensesTotal;
    final totalRecords =
        receipts.length +
        invoices.length +
        allOrders.length +
        expenses.length +
        purchases.length +
        bookings.length +
        drafts.length +
        customerReceipts.length +
        inventoryUpdates.length +
        productions.length +
        materialUsages.length +
        materialUpdates.length +
        prodItemUpdates.length;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: appBar(
        context: context,
        title: '$scopeTitle Session',
        backAction: () => Navigator.of(context).pop(),
        widget: ReportExportButton(
          showRollWidthEntries: true,
          buildSpec: () {
            final sales = returnReceiptProviderSingle()
                .receipts
                .where(
                  (r) => _matchesRecord(
                    r.sessionUuid,
                    r.createdAt,
                    r.departmentUuidNew ?? r.departmentUuid?.toString(),
                  ),
                )
                .toList();
            final invoices = returnInvoicesProvider()
                .invoicesMain
                .where(
                  (inv) => _matchesRecord(
                    inv.sessionUuid,
                    inv.createdAt,
                    inv.departmentUuidNew ?? inv.departmentUuid?.toString(),
                  ),
                )
                .toList();
            final expenses = returnExpensesProvider(context, listen: false)
                .expensesMain
                .where(
                  (e) =>
                      !e.isStockPurchase &&
                      _matchesRecord(
                        e.sessionUuid,
                        e.createdDate,
                        e.departmentUuid,
                      ),
                )
                .toList();
            final orders = returnOrdersProvider()
                .orders
                .where(
                  (o) => _matchesRecord(
                    o.sessionUuid,
                    o.createdAt,
                    o.departmentUuid,
                  ),
                )
                .toList();
            final purchases = returnPurchaseProvider()
                .purchases
                .where(
                  (p) => _matchesRecord(
                    p.sessionUuid,
                    p.createdAt,
                    p.departmentUuid,
                  ),
                )
                .toList();
            final bookings = returnBookingRecordsProvider()
                .bookings()
                .where(
                  (b) => _matchesRecord(
                    b.sessionUuid,
                    b.createdAt,
                    b.departmentUuid,
                  ),
                )
                .toList();
            final rows = <List<String>>[
              for (final r in sales)
                [
                  'Sale',
                  r.customerName ?? 'Walk-in',
                  r.staffName ?? '',
                  _formatShortTime(r.createdAt),
                  formatMoneyMid(amount: r.getTotalRevenue(), context: context),
                ],
              for (final inv in invoices)
                [
                  'Invoice',
                  inv.customerName ?? 'Walk-in',
                  inv.staffName,
                  _formatShortTime(inv.createdAt),
                  formatMoneyMid(
                    amount: inv.getTotalMainRevenueInvoice(),
                    context: context,
                  ),
                ],
              for (final o in orders)
                [
                  'Order',
                  o.customerName ?? 'Walk-in',
                  o.staffName ?? '',
                  _formatShortTime(o.createdAt),
                  formatMoneyMid(amount: o.total ?? 0, context: context),
                ],
              for (final exp in expenses)
                [
                  'Expense',
                  exp.name,
                  exp.creator ?? exp.staffName ?? '',
                  _formatShortTime(exp.createdDate ?? DateTime.now()),
                  formatMoneyMid(amount: exp.amount, context: context),
                ],
              for (final p in purchases)
                [
                  'Purchase',
                  p.supplierName ?? 'Purchase',
                  p.staffName ?? '',
                  _formatShortTime(p.createdAt),
                  formatMoneyMid(amount: p.total ?? 0, context: context),
                ],
              for (final b in bookings)
                [
                  'Booking',
                  b.roomName,
                  b.staffName ?? '',
                  _formatShortTime(b.createdAt),
                  formatMoneyMid(
                    amount:
                        b.isCancelled ? b.paid : b.amount + b.overstayCharge,
                    context: context,
                  ),
                ],
              for (final v in extractVoidedCartItems(sales, invoices: invoices))
                [
                  'Voided Cart Item',
                  '${v.itemName} (${v.refCode})${v.voidReason != null ? ' — ${v.voidReason}' : ''}',
                  v.staffName,
                  _formatShortTime(v.createdAt),
                  formatMoneyMid(amount: v.amount, context: context),
                ],
            ];
            return ReportExportSpec(
              reportName: '$scopeTitle Session Breakdown',
              fileSlug:
                  'session_${widget.session.uuid.split('-').first}',
              sections: [
                ExportTableSection<List<String>>(
                  title: 'Session Records',
                  columns: [
                    ExportColumn<List<String>>(
                      id: 'category',
                      label: 'Category',
                      value: (r) => r[0],
                    ),
                    ExportColumn<List<String>>(
                      id: 'reference',
                      label: 'Reference / Name',
                      value: (r) => r[1],
                    ),
                    ExportColumn<List<String>>(
                      id: 'staff',
                      label: 'Staff',
                      value: (r) => r[2],
                    ),
                    ExportColumn<List<String>>(
                      id: 'date',
                      label: 'Date / Time',
                      value: (r) => r[3],
                    ),
                    ExportColumn<List<String>>(
                      id: 'amount',
                      label: 'Amount',
                      value: (r) => r[4],
                      align: ExportAlign.right,
                    ),
                  ],
                  rows: rows,
                  roll: const RollLayout(
                    cols58: ['category', 'amount'],
                    cols80: ['category', 'reference', 'amount'],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1020),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Session Overview Card ─────────────────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: theme.lightModeColor.prColor300.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.timelapse_rounded,
                              size: 20,
                              color: theme.lightModeColor.prColor300,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  scopeTitle,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: theme.mobileTexts.h4.fontSize,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Session ID: ${s.uuid.length > 8 ? s.uuid.substring(0, 8) : s.uuid} • Duration: $durationLabel',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isOpen
                                      ? Colors.green.shade50
                                      : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color:
                                    isOpen
                                        ? Colors.green.shade300
                                        : Colors.grey.shade300,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color:
                                        isOpen
                                            ? Colors.green.shade600
                                            : Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isOpen ? 'Open' : 'Closed',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        isOpen
                                            ? Colors.green.shade700
                                            : Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1),
                      ),
                      Wrap(
                        spacing: 24,
                        runSpacing: 10,
                        children: [
                          _metaItem(
                            icon: Icons.login_rounded,
                            color: Colors.green.shade700,
                            label: 'Opened',
                            value: _formatDateTime(s.openedAt),
                            sub:
                                '${s.openedByName ?? 'Staff'}${s.openMode != null && s.openMode != BusinessOpenRule.manual ? ' (Auto)' : ''}',
                          ),
                          _metaItem(
                            icon: Icons.logout_rounded,
                            color:
                                isOpen
                                    ? Colors.orange.shade700
                                    : Colors.red.shade700,
                            label: 'Closed',
                            value:
                                s.closedAt != null
                                    ? _formatDateTime(s.closedAt!)
                                    : 'Still Active',
                            sub:
                                isOpen
                                    ? 'Session currently running'
                                    : '${s.closedByName ?? 'Staff'}${s.closeMode != null && s.closeMode != BusinessCloseRule.manual ? ' (Auto)' : ''}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // ── KPI Summary Strip ─────────────────────────────────────
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _kpiCard(
                        label: 'Sales (${receipts.length})',
                        value: '$currency${fmt.format(salesRevenue)}',
                        color: theme.lightModeColor.prColor300,
                        icon: Icons.point_of_sale_rounded,
                      ),
                      _kpiCard(
                        label: 'Expenses (${expenses.length})',
                        value: '$currency${fmt.format(expensesTotal)}',
                        color: Colors.red.shade600,
                        icon: Icons.money_off_rounded,
                      ),
                      _kpiCard(
                        label: 'Net Cash Flow',
                        value: '$currency${fmt.format(netCashFlow)}',
                        color:
                            netCashFlow >= 0
                                ? Colors.green.shade700
                                : Colors.red.shade700,
                        icon: Icons.account_balance_wallet_outlined,
                      ),
                      if (invoices.isNotEmpty)
                        _kpiCard(
                          label: 'Invoices (${invoices.length})',
                          value: '$currency${fmt.format(invoicesTotal)}',
                          color: Colors.indigo,
                          icon: Icons.receipt_long_outlined,
                        ),
                      if (purchases.isNotEmpty)
                        _kpiCard(
                          label: 'Purchases (${purchases.length})',
                          value: '$currency${fmt.format(purchasesTotal)}',
                          color: Colors.deepOrange,
                          icon: Icons.shopping_bag_outlined,
                        ),
                      if (bookings.isNotEmpty)
                        _kpiCard(
                          label: 'Bookings (${bookings.length})',
                          value: '$currency${fmt.format(bookingsTotal)}',
                          color: Colors.teal,
                          icon: Icons.hotel_outlined,
                        ),
                      _kpiCard(
                        label: 'Total Records',
                        value: '$totalRecords',
                        color: Colors.blueGrey.shade700,
                        icon: Icons.layers_outlined,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ── Category Record Lists ─────────────────────────────────
                _buildCategorySection(
                  keyId: 'sales',
                  title: 'Sales & Receipts',
                  icon: Icons.point_of_sale_rounded,
                  accent: theme.lightModeColor.prColor300,
                  count: receipts.length,
                  totalLabel: '$currency${fmt.format(salesRevenue)}',
                  emptyMessage: 'No sales recorded in this session.',
                  children:
                      receipts.map((r) {
                        final itemCount = r.items?.length ?? 0;
                        final totalQty =
                            r.items?.fold<num>(
                              0,
                              (sum, it) => sum + it.quantity,
                            ) ??
                            0;
                        final customer =
                            r.customerName?.trim().isNotEmpty == true
                                ? r.customerName!
                                : 'Walk-in Customer';
                        final staff =
                            r.staffName?.trim().isNotEmpty == true
                                ? r.staffName!
                                : 'Staff';
                        final receiptCode =
                            r.barcode?.trim().isNotEmpty == true
                                ? '#${r.barcode}'
                                : (r.id != null ? '#${r.id}' : '');
                        return _recordTile(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (_) => ReceiptPage(
                                      response: CheckoutResponse(receipt: r),
                                      isMain: false,
                                    ),
                              ),
                            );
                          },
                          leadingIcon: Icons.receipt_outlined,
                          accent: theme.lightModeColor.prColor300,
                          title:
                              '${receiptCode.isNotEmpty ? '$receiptCode • ' : ''}$customer',
                          subtitle:
                              'Staff: $staff  •  $itemCount ${itemCount == 1 ? 'item' : 'items'}${totalQty > 0 ? ' (${fmt.format(totalQty)} qty)' : ''}  •  ${_formatShortTime(r.createdAt)}',
                          badge: r.paymentMethod,
                          amount: '$currency${fmt.format(r.getTotalRevenue())}',
                          showChevron: true,
                        );
                      }).toList(),
                ),

                _buildCategorySection(
                  keyId: 'voided_items',
                  title: 'Voided / Deleted Cart Items',
                  icon: Icons.remove_shopping_cart_outlined,
                  accent: Colors.red.shade700,
                  count: voidedItems.length,
                  totalLabel: '$currency${fmt.format(voidedItemsTotal)}',
                  emptyMessage: 'No voided or deleted cart items in this session.',
                  children:
                      voidedItems
                          .map((entry) => VoidedCartItemTile(entry: entry))
                          .toList(),
                ),

                if (invoices.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'invoices',
                    title: 'Invoices',
                    icon: Icons.description_outlined,
                    accent: Colors.indigo,
                    count: invoices.length,
                    totalLabel: '$currency${fmt.format(invoicesTotal)}',
                    emptyMessage: 'No invoices in this session.',
                    children:
                        invoices.map((inv) {
                          final itemCount = inv.items?.length ?? 0;
                          final customer =
                              inv.customerName?.trim().isNotEmpty == true
                                  ? inv.customerName!
                                  : 'Customer';
                          return _recordTile(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => ReceiptPage(
                                        response: CheckoutResponse(
                                          invoice: inv,
                                        ),
                                        isMain: false,
                                      ),
                                ),
                              );
                            },
                            leadingIcon: Icons.description_outlined,
                            accent: Colors.indigo,
                            title:
                                '${inv.barcode?.isNotEmpty == true ? '#${inv.barcode} • ' : ''}$customer',
                            subtitle:
                                'Staff: ${inv.staffName}  •  $itemCount ${itemCount == 1 ? 'item' : 'items'}  •  ${_formatShortTime(inv.createdAt)}',
                            badge: inv.paymentMethod,
                            amount:
                                '$currency${fmt.format(inv.getTotalMainRevenueInvoice())}',
                            showChevron: true,
                          );
                        }).toList(),
                  ),

                if (orders.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'orders',
                    title: 'Orders',
                    icon: Icons.shopping_cart_outlined,
                    accent: Colors.blue.shade700,
                    count: orders.length,
                    totalLabel: '$currency${fmt.format(ordersTotal)}',
                    emptyMessage: 'No orders in this session.',
                    children:
                        orders.map((o) {
                          final customer =
                              o.customerName?.trim().isNotEmpty == true
                                  ? o.customerName!
                                  : 'Order #${o.barcode ?? ''}';
                          return _recordTile(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => ReceiptPage(
                                        response: CheckoutResponse(order: o),
                                        isMain: false,
                                      ),
                                ),
                              );
                            },
                            leadingIcon: Icons.shopping_cart_outlined,
                            accent: Colors.blue.shade700,
                            title: customer,
                            subtitle:
                                'Staff: ${o.staffName ?? 'Staff'}  •  ${_formatShortTime(o.createdAt)}',
                            amount: '$currency${fmt.format(o.total ?? 0)}',
                            showChevron: true,
                          );
                        }).toList(),
                  ),

                if (bookingOrders.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'booking_orders',
                    title: 'Room Booking Orders',
                    icon: Icons.room_service_outlined,
                    accent: Colors.teal,
                    count: bookingOrders.length,
                    totalLabel: '$currency${fmt.format(bookingOrdersTotal)}',
                    emptyMessage: 'No booking orders in this session.',
                    children:
                        bookingOrders.map((o) {
                          return _recordTile(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => ReceiptPage(
                                        response: CheckoutResponse(order: o),
                                        isMain: false,
                                      ),
                                ),
                              );
                            },
                            leadingIcon: Icons.room_service_outlined,
                            accent: Colors.teal,
                            title:
                                o.customerName?.trim().isNotEmpty == true
                                    ? o.customerName!
                                    : 'Booking Order #${o.barcode ?? ''}',
                            subtitle:
                                'Staff: ${o.staffName ?? 'Staff'}  •  ${_formatShortTime(o.createdAt)}',
                            amount: '$currency${fmt.format(o.total ?? 0)}',
                            showChevron: true,
                          );
                        }).toList(),
                  ),

                _buildCategorySection(
                  keyId: 'expenses',
                  title: 'Expenses',
                  icon: Icons.money_off_rounded,
                  accent: Colors.red.shade600,
                  count: expenses.length,
                  totalLabel: '$currency${fmt.format(expensesTotal)}',
                  emptyMessage: 'No expenses recorded in this session.',
                  children:
                      expenses.map((e) {
                        return _recordTile(
                          leadingIcon: Icons.receipt_long_outlined,
                          accent: Colors.red.shade600,
                          title: e.name,
                          subtitle:
                              'Staff: ${e.creator ?? 'Staff'}  •  ${e.createdDate != null ? _formatShortTime(e.createdDate!) : ''}',
                          amount: '$currency${fmt.format(e.amount)}',
                        );
                      }).toList(),
                ),

                if (purchases.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'purchases',
                    title: 'Purchases',
                    icon: Icons.shopping_bag_outlined,
                    accent: Colors.deepOrange,
                    count: purchases.length,
                    totalLabel: '$currency${fmt.format(purchasesTotal)}',
                    emptyMessage: 'No purchases in this session.',
                    children:
                        purchases.map((p) {
                          final itemCount = p.items?.length ?? 0;
                          return _recordTile(
                            leadingIcon: Icons.shopping_bag_outlined,
                            accent: Colors.deepOrange,
                            title: p.supplierName ?? 'Purchase',
                            subtitle:
                                'Staff: ${p.staffName ?? 'Staff'}  •  $itemCount ${itemCount == 1 ? 'item' : 'items'}  •  ${_formatShortTime(p.createdAt)}',
                            amount: '$currency${fmt.format(p.total ?? 0)}',
                          );
                        }).toList(),
                  ),

                if (bookings.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'bookings',
                    title: 'Room Bookings',
                    icon: Icons.hotel_outlined,
                    accent: Colors.teal.shade700,
                    count: bookings.length,
                    totalLabel: '$currency${fmt.format(bookingsTotal)}',
                    emptyMessage: 'No bookings in this session.',
                    children:
                        bookings.map((b) {
                          return _recordTile(
                            leadingIcon: Icons.bed_outlined,
                            accent: Colors.teal.shade700,
                            title:
                                '${b.roomName} • ${b.customerName ?? 'Guest'}',
                            // Cancelled and no-show: the amount is what
                            // was kept.
                            subtitle:
                                b.isCancelled
                                    ? '${_formatShortTime(b.createdAt)} • Cancelled'
                                    : b.isNoShow
                                    ? '${_formatShortTime(b.createdAt)} • No-Show'
                                    : _formatShortTime(b.createdAt),
                            amount:
                                '$currency${fmt.format(bookingSessionAmount(b))}',
                          );
                        }).toList(),
                  ),

                if (productions.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'productions',
                    title: 'Production Records',
                    icon: Icons.precision_manufacturing_outlined,
                    accent: Colors.purple.shade700,
                    count: productions.length,
                    totalLabel: '$currency${fmt.format(productionsCost)}',
                    emptyMessage: 'No production records in this session.',
                    children:
                        productions.map((p) {
                          return _recordTile(
                            leadingIcon: Icons.factory_outlined,
                            accent: Colors.purple.shade700,
                            title:
                                '${p.itemName ?? 'Production'} (×${fmt.format(p.quantity ?? 0)})',
                            subtitle:
                                'Staff: ${p.staffName ?? 'Staff'}  •  ${p.createdAt != null ? _formatShortTime(p.createdAt!) : ''}',
                            amount: '$currency${fmt.format(p.getTotalCost())}',
                          );
                        }).toList(),
                  ),

                if (materialUsages.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'usages',
                    title: 'Material Usage Records',
                    icon: Icons.inventory_2_outlined,
                    accent: Colors.brown.shade600,
                    count: materialUsages.length,
                    totalLabel: '$currency${fmt.format(usagesCost)}',
                    emptyMessage: 'No material usages in this session.',
                    children:
                        materialUsages.map((u) {
                          return _recordTile(
                            leadingIcon: Icons.layers_outlined,
                            accent: Colors.brown.shade600,
                            title:
                                '${u.materialName} (×${fmt.format(u.quantity)})',
                            subtitle:
                                'Staff: ${u.staffName ?? 'Staff'}  •  ${u.createdAt != null ? _formatShortTime(u.createdAt!) : ''}',
                            amount: '$currency${fmt.format(u.getTotalCost())}',
                          );
                        }).toList(),
                  ),

                if (drafts.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'drafts',
                    title: 'Drafts',
                    icon: Icons.edit_note_rounded,
                    accent: Colors.amber.shade800,
                    count: drafts.length,
                    emptyMessage: 'No drafts in this session.',
                    children:
                        drafts.map((d) {
                          return _recordTile(
                            leadingIcon: Icons.edit_note_rounded,
                            accent: Colors.amber.shade800,
                            title:
                                d.customerName?.isNotEmpty == true
                                    ? d.customerName!
                                    : (d.cartName ?? 'Draft'),
                            subtitle:
                                'Staff: ${d.staffName ?? 'Staff'}  •  ${_formatShortTime(d.createdAt)}',
                            amount: '$currency${fmt.format(d.total ?? 0)}',
                          );
                        }).toList(),
                  ),

                if (customerReceipts.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'cust_receipts',
                    title: 'Customer Account Receipts',
                    icon: Icons.account_balance_outlined,
                    accent: Colors.cyan.shade700,
                    count: customerReceipts.length,
                    emptyMessage: 'No customer receipts in this session.',
                    children:
                        customerReceipts.map((c) {
                          return _recordTile(
                            leadingIcon: Icons.account_balance_outlined,
                            accent: Colors.cyan.shade700,
                            title:
                                '${c.customerName ?? 'Customer'} • ${c.title ?? ''}',
                            subtitle:
                                'Staff: ${c.staffName ?? 'Staff'}  •  ${c.createdAt != null ? _formatShortTime(c.createdAt!) : ''}',
                            amount:
                                '${c.isAdd ? '+' : '-'}$currency${fmt.format(c.amount ?? 0)}',
                          );
                        }).toList(),
                  ),

                if (inventoryUpdates.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'inv_updates',
                    title: 'Inventory Updates',
                    icon: Icons.sync_alt_rounded,
                    accent: Colors.blueGrey,
                    count: inventoryUpdates.length,
                    emptyMessage: 'No inventory updates in this session.',
                    children:
                        inventoryUpdates.map((u) {
                          return _recordTile(
                            leadingIcon: Icons.sync_alt_rounded,
                            accent: Colors.blueGrey,
                            title: '${u.title} • ${u.itemName ?? ''}',
                            subtitle:
                                'Staff: ${u.staffName ?? 'Staff'}  •  ${u.createdAt != null ? _formatShortTime(u.createdAt!) : ''}',
                            amount: '${u.oldValue ?? ''} → ${u.newValue ?? ''}',
                          );
                        }).toList(),
                  ),

                if (materialUpdates.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'mat_updates',
                    title: 'Material Quantity Updates',
                    icon: Icons.tune_rounded,
                    accent: Colors.blueGrey,
                    count: materialUpdates.length,
                    emptyMessage: 'No material updates in this session.',
                    children:
                        materialUpdates.map((h) {
                          return _recordTile(
                            leadingIcon: Icons.tune_rounded,
                            accent: Colors.blueGrey,
                            title: '${h.title} • ${h.itemName ?? ''}',
                            subtitle:
                                'Staff: ${h.staffName ?? 'Staff'}  •  ${h.createdAt != null ? _formatShortTime(h.createdAt!) : ''}',
                            amount: '${h.oldValue ?? ''} → ${h.newValue ?? ''}',
                          );
                        }).toList(),
                  ),

                if (prodItemUpdates.isNotEmpty)
                  _buildCategorySection(
                    keyId: 'prod_updates',
                    title: 'Production Item Updates',
                    icon: Icons.tune_rounded,
                    accent: Colors.blueGrey,
                    count: prodItemUpdates.length,
                    emptyMessage: 'No production item updates in this session.',
                    children:
                        prodItemUpdates.map((h) {
                          return _recordTile(
                            leadingIcon: Icons.tune_rounded,
                            accent: Colors.blueGrey,
                            title: '${h.title} • ${h.itemName ?? ''}',
                            subtitle:
                                'Staff: ${h.staffName ?? 'Staff'}  •  ${h.createdAt != null ? _formatShortTime(h.createdAt!) : ''}',
                            amount: '${h.oldValue ?? ''} → ${h.newValue ?? ''}',
                          );
                        }).toList(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _metaItem({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    String? sub,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 7),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
            if (sub != null && sub.isNotEmpty)
              Text(
                sub,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
          ],
        ),
      ],
    );
  }

  Widget _kpiCard({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySection({
    required String keyId,
    required String title,
    required IconData icon,
    required Color accent,
    required int count,
    String? totalLabel,
    required String emptyMessage,
    required List<Widget> children,
  }) {
    final isExpanded = _expandedSections.contains(keyId);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _expandedSections.remove(keyId);
                } else {
                  _expandedSections.add(keyId);
                }
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(icon, size: 17, color: accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$count',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (totalLabel != null) ...[
                    Text(
                      totalLabel,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: Colors.grey.shade600,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1),
            if (children.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  emptyMessage,
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(10),
                itemCount: children.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, i) => children[i],
              ),
          ],
        ],
      ),
    );
  }

  Widget _recordTile({
    VoidCallback? onTap,
    required IconData leadingIcon,
    required Color accent,
    required String title,
    required String subtitle,
    String? badge,
    required String amount,
    bool showChevron = false,
  }) {
    return Material(
      color: Colors.grey.shade50,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Icon(leadingIcon, size: 17, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (badge != null && badge.trim().isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              badge,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                amount,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: Colors.grey.shade500,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
