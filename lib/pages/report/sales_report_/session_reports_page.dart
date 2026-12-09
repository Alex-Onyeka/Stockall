import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_customer_account_receipts/customer_account_receipts.dart';
import 'package:stockall/classes/temp_expenses/temp_expenses_class.dart';
import 'package:stockall/classes/temp_inventory_updates/temp_inventory_update_class.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_purchase/temp_purchase.dart';
import 'package:stockall/components/major/top_banner.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/customer_account_receipts_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/expenses_provider.dart';
import 'package:stockall/providers/inventory_updates_provider.dart';
import 'package:stockall/providers/purchase_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

class SessionReportsPage extends StatefulWidget {
  const SessionReportsPage({super.key});

  @override
  State<SessionReportsPage> createState() => _SessionReportsPageState();
}

class _SessionReportsPageState extends State<SessionReportsPage> {
  String? _selectedDeptFilter; // null = All

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sid = returnShopProvider().userShop()?.shopId;
      if (sid != null) {
        returnBusinessSessionProviderSingle().loadSessions(sid);
      }
    });
  }

  String _formatDateTime(DateTime dt) =>
      DateFormat('MMM d, yyyy • h:mm a').format(dt.toLocal());

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shop = context.watch<ShopProvider>().userShop();
    final sessionProvider = context.watch<BusinessSessionProvider>();
    final deptProvider = context.watch<DepartmentProvider>();
    final receiptsProvider = context.watch<ReceiptsProvider>();
    final expensesProvider = context.watch<ExpensesProvider>();
    final currency = shop?.currency ?? '';
    final fmt = NumberFormat('#,##0.##');

    final allSessions = sessionProvider.sessions;
    final filteredSessions =
        _selectedDeptFilter == null
            ? allSessions
            : allSessions.where((s) {
              if (_selectedDeptFilter == '__MAIN__') {
                return s.departmentUuid == null || s.departmentUuid!.isEmpty;
              }
              return s.departmentUuid == _selectedDeptFilter;
            }).toList();

    return Scaffold(
      body: Column(
        children: [
          TopBanner(
            title: 'Business Sessions',
            subTitle: 'View compiled sales & records per open/close period',
            theme: theme,
            topSpace: 25,
            bottomSpace: 30,
            isMain: true,
            iconSvg: reportIconSvg,
            altText: 'Refresh',
            altAction:
                shop?.shopId == null
                    ? null
                    : () => sessionProvider.loadSessions(
                      shop!.shopId!,
                      forceRefresh: true,
                    ),
          ),
          if (shop?.manageDepartments == true &&
              deptProvider.departments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedDeptFilter,
                  decoration: InputDecoration(
                    labelText: 'Department',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Departments'),
                    ),
                    const DropdownMenuItem<String?>(
                      value: '__MAIN__',
                      child: Text('Main Shop'),
                    ),
                    ...deptProvider.departments.map(
                      (d) => DropdownMenuItem<String?>(
                        value: d.uuid,
                        child: Text(d.name),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _selectedDeptFilter = v),
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child:
                    sessionProvider.isLoading && filteredSessions.isEmpty
                        ? Center(
                          child: CircularProgressIndicator(
                            color: theme.lightModeColor.prColor300,
                          ),
                        )
                        : filteredSessions.isEmpty
                        ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'No business sessions recorded yet.',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: theme.mobileTexts.b3.fontSize,
                              ),
                            ),
                          ),
                        )
                        : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                          itemCount: filteredSessions.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final session = filteredSessions[index];
                            final sessionReceipts =
                                receiptsProvider.receipts
                                    .where(
                                      (r) =>
                                          countsAsSale(r) &&
                                          sessionMatchesRecord(
                                            session: session,
                                            recordSessionUuid: r.sessionUuid,
                                            recordCreatedAt:
                                                r.createdAt.toLocal(),
                                          ),
                                    )
                                    .toList();
                            final sessionExpenses =
                                expensesProvider.expensesMain
                                    .where(
                                      (e) => sessionMatchesRecord(
                                        session: session,
                                        recordSessionUuid: e.sessionUuid,
                                        recordCreatedAt:
                                            e.createdDate?.toLocal(),
                                      ),
                                    )
                                    .toList();

                            final totalSales = sessionReceipts.fold<double>(
                              0.0,
                              (sum, r) => sum + r.getTotalRevenue(),
                            );
                            final totalExpenses = sessionExpenses.fold<double>(
                              0.0,
                              (sum, e) => sum + e.amount,
                            );

                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                mouseCursor: SystemMouseCursors.click,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (_) => SessionDetailReportPage(
                                            session: session,
                                          ),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color:
                                          session.isOpen
                                              ? Colors.green.shade300
                                              : Colors.grey.shade300,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color.fromARGB(12, 0, 0, 0),
                                        blurRadius: 8,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              session.departmentName ??
                                                  'Main Shop',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b2
                                                        .fontSize,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  session.isOpen
                                                      ? Colors.green.withValues(
                                                        alpha: 0.14,
                                                      )
                                                      : Colors.grey.withValues(
                                                        alpha: 0.14,
                                                      ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              session.isOpen ? 'OPEN' : 'CLOSED',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color:
                                                    session.isOpen
                                                        ? Colors.green.shade800
                                                        : Colors.grey.shade800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.play_circle_outline_rounded,
                                            size: 16,
                                            color: Colors.green.shade700,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'Opened: ${_formatDateTime(session.openedAt)} • ${session.openedByName ?? 'Staff'}',
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b4
                                                        .fontSize,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.stop_circle_outlined,
                                            size: 16,
                                            color:
                                                session.isOpen
                                                    ? Colors.orange.shade700
                                                    : Colors.red.shade400,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              session.closedAt != null
                                                  ? 'Closed: ${_formatDateTime(session.closedAt!)} • ${session.closedByName ?? 'Staff'}'
                                                  : 'Closed: Still Open',
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b4
                                                        .fontSize,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        child: Divider(height: 1),
                                      ),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          _metricChip(
                                            theme,
                                            'Sales (${sessionReceipts.length})',
                                            '$currency${fmt.format(totalSales)}',
                                          ),
                                          _metricChip(
                                            theme,
                                            'Expenses (${sessionExpenses.length})',
                                            '$currency${fmt.format(totalExpenses)}',
                                          ),
                                          _metricChip(
                                            theme,
                                            'Net',
                                            '$currency${fmt.format(totalSales - totalExpenses)}',
                                            bold: true,
                                          ),
                                          Icon(
                                            Icons.arrow_forward_ios_rounded,
                                            size: 14,
                                            color: Colors.grey.shade500,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricChip(
    dynamic theme,
    String label,
    String value, {
    bool bold = false,
  }) {
    return Column(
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
            fontSize: 13,
            fontWeight: bold ? FontWeight.bold : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class SessionDetailReportPage extends StatefulWidget {
  final BusinessSession session;
  const SessionDetailReportPage({super.key, required this.session});

  @override
  State<SessionDetailReportPage> createState() =>
      _SessionDetailReportPageState();
}

class _SessionDetailReportPageState extends State<SessionDetailReportPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final sid = widget.session.shopId;
      final start = widget.session.openedAt;
      final end = widget.session.closedAt ?? DateTime.now();
      returnReceiptProviderSingle().loadReceipts(
        sid,
        startDate: start,
        endDate: end,
      );
      returnExpensesProviderSingle().getExpenses(
        sid,
        startDate: start,
        endDate: end,
      );
      returnPurchaseProvider().loadPurchases(
        sid,
        startDate: start,
        endDate: end,
      );
      returnCustomerAccountReceiptsProvider().getCustomerAccountReceipts(
        sid,
      );
    });
  }

  String _formatDateTime(DateTime dt) =>
      DateFormat('MMM d, yyyy • h:mm a').format(dt.toLocal());

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final theme = returnTheme(context);
    final shop = context.watch<ShopProvider>().userShop();
    final currency = shop?.currency ?? '';
    final fmt = NumberFormat('#,##0.##');

    final receipts =
        context
            .watch<ReceiptsProvider>()
            .receipts
            .where(
              (r) => sessionMatchesRecord(
                session: s,
                recordSessionUuid: r.sessionUuid,
                recordCreatedAt: r.createdAt.toLocal(),
              ),
            )
            .toList();
    final expenses =
        context
            .watch<ExpensesProvider>()
            .expensesMain
            .where(
              (e) => sessionMatchesRecord(
                session: s,
                recordSessionUuid: e.sessionUuid,
                recordCreatedAt: e.createdDate?.toLocal(),
              ),
            )
            .toList();
    final purchases =
        context
            .watch<PurchaseProvider>()
            .purchases
            .where(
              (p) => sessionMatchesRecord(
                session: s,
                recordSessionUuid: p.sessionUuid,
                recordCreatedAt: p.createdAt.toLocal(),
              ),
            )
            .toList();
    final customerReceipts =
        context
            .watch<CustomerAccountReceiptsProvider>()
            .customerAccountReceipts
            .where(
              (c) => sessionMatchesRecord(
                session: s,
                recordSessionUuid: c.sessionUuid,
                recordCreatedAt: c.createdAt?.toLocal(),
              ),
            )
            .toList();
    final bookings =
        context
            .watch<BookingRecordsProvider>()
            .bookings()
            .where(
              (b) => sessionMatchesRecord(
                session: s,
                recordSessionUuid: b.sessionUuid,
                recordCreatedAt: b.createdAt.toLocal(),
              ),
            )
            .toList();
    final inventoryUpdates =
        context
            .watch<InventoryUpdatesProvider>()
            .inventoryUpdates
            .where(
              (u) => sessionMatchesRecord(
                session: s,
                recordSessionUuid: u.sessionUuid,
                recordCreatedAt: u.createdAt?.toLocal(),
              ),
            )
            .toList();

    final totalSales = receipts
        .where(countsAsSale)
        .fold<double>(0.0, (sum, r) => sum + r.getTotalRevenue());
    final totalExpenses = expenses.fold<double>(
      0.0,
      (sum, e) => sum + e.amount,
    );

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: appBar(
          context: context,
          title: s.departmentName ?? 'Main Shop',
          backAction: () => Navigator.of(context).pop(),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
                        'Opened: ${_formatDateTime(s.openedAt)} • ${s.openedByName ?? 'Staff'}',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        s.closedAt != null
                            ? 'Closed: ${_formatDateTime(s.closedAt!)} • ${s.closedByName ?? 'Staff'}'
                            : 'Status: Still Open',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1),
                      ),
                      Wrap(
                        spacing: 20,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Sales: $currency${fmt.format(totalSales)} (${receipts.length})',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            'Expenses: $currency${fmt.format(totalExpenses)} (${expenses.length})',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            'Net: $currency${fmt.format(totalSales - totalExpenses)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.lightModeColor.prColor300,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                TabBar(
                  isScrollable: true,
                  labelColor: theme.lightModeColor.prColor300,
                  indicatorColor: theme.lightModeColor.prColor300,
                  unselectedLabelColor: Colors.grey.shade600,
                  tabs: const [
                    Tab(text: 'Sales'),
                    Tab(text: 'Expenses'),
                    Tab(text: 'Purchases'),
                    Tab(text: 'Customer Accts'),
                    Tab(text: 'Bookings'),
                    Tab(text: 'Inventory'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _buildReceiptsTab(receipts, currency, fmt),
                      _buildExpensesTab(expenses, currency, fmt),
                      _buildPurchasesTab(purchases, currency, fmt),
                      _buildCustomerReceiptsTab(
                        customerReceipts,
                        currency,
                        fmt,
                      ),
                      _buildBookingsTab(bookings, currency, fmt),
                      _buildInventoryTab(inventoryUpdates),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(String label) => Center(
    child: Text(label, style: TextStyle(color: Colors.grey.shade600)),
  );

  Widget _rowCard({
    required String title,
    required String subtitle,
    required String trailing,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            trailing,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptsTab(
    List<TempMainReceipt> list,
    String currency,
    NumberFormat fmt,
  ) {
    if (list.isEmpty) return _empty('No sales in this session');
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final r = list[i];
        return _rowCard(
          title:
              '${r.customerName?.isNotEmpty == true ? r.customerName : 'Walk-in'} • ${r.paymentMethod}',
          subtitle: '${_formatDateTime(r.createdAt)} • ${r.staffName ?? ''}',
          trailing: '$currency${fmt.format(r.getTotalRevenue())}',
        );
      },
    );
  }

  Widget _buildExpensesTab(
    List<TempExpensesClass> list,
    String currency,
    NumberFormat fmt,
  ) {
    if (list.isEmpty) return _empty('No expenses in this session');
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final e = list[i];
        return _rowCard(
          title: e.name,
          subtitle:
              '${e.createdDate != null ? _formatDateTime(e.createdDate!) : ''} • ${e.creator ?? ''}',
          trailing: '$currency${fmt.format(e.amount)}',
        );
      },
    );
  }

  Widget _buildPurchasesTab(
    List<TempPurchase> list,
    String currency,
    NumberFormat fmt,
  ) {
    if (list.isEmpty) return _empty('No purchases in this session');
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final p = list[i];
        return _rowCard(
          title: p.supplierName ?? 'Purchase',
          subtitle: '${_formatDateTime(p.createdAt)} • ${p.staffName ?? ''}',
          trailing: '$currency${fmt.format(p.total ?? 0)}',
        );
      },
    );
  }

  Widget _buildCustomerReceiptsTab(
    List<CustomerAccountReceipts> list,
    String currency,
    NumberFormat fmt,
  ) {
    if (list.isEmpty) {
      return _empty('No customer account receipts in this session');
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final c = list[i];
        return _rowCard(
          title: '${c.customerName ?? 'Customer'} • ${c.title ?? ''}',
          subtitle:
              '${c.createdAt != null ? _formatDateTime(c.createdAt!) : ''} • ${c.staffName ?? ''}',
          trailing:
              '${c.isAdd ? '+' : '-'}$currency${fmt.format(c.amount ?? 0)}',
        );
      },
    );
  }

  Widget _buildBookingsTab(
    List<BookingRecord> list,
    String currency,
    NumberFormat fmt,
  ) {
    if (list.isEmpty) return _empty('No bookings in this session');
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final b = list[i];
        return _rowCard(
          title: '${b.roomName} • ${b.customerName ?? 'Guest'}',
          subtitle: _formatDateTime(b.createdAt),
          trailing: '$currency${fmt.format(b.amount)}',
        );
      },
    );
  }

  Widget _buildInventoryTab(List<TempInventoryUpdateClass> list) {
    if (list.isEmpty) return _empty('No inventory updates in this session');
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final u = list[i];
        return _rowCard(
          title: '${u.title} • ${u.itemName ?? ''}',
          subtitle:
              '${u.createdAt != null ? _formatDateTime(u.createdAt!) : ''} • ${u.staffName ?? ''}',
          trailing: '${u.oldValue ?? ''} → ${u.newValue ?? ''}',
        );
      },
    );
  }
}
