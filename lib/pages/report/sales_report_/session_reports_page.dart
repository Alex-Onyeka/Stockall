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
    final shop = context.watch<ShopProvider>().userShop();
    final sessionProvider = context.watch<BusinessSessionProvider>();
    final deptProvider = context.watch<DepartmentProvider>();
    final receiptsProvider = context.watch<ReceiptsProvider>();
    final expensesProvider = context.watch<ExpensesProvider>();
    final currency = shop?.currency ?? '';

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
      appBar: AppBar(
        title: const Text('Business Session Reports'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed:
                shop?.shopId == null
                    ? null
                    : () => sessionProvider.loadSessions(
                      shop!.shopId!,
                      forceRefresh: true,
                    ),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (shop?.manageDepartments == true &&
              deptProvider.departments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: DropdownButtonFormField<String?>(
                value: _selectedDeptFilter,
                decoration: const InputDecoration(
                  labelText: 'Filter by Department',
                  border: OutlineInputBorder(),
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
          Expanded(
            child:
                sessionProvider.isLoading && filteredSessions.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : filteredSessions.isEmpty
                    ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No business sessions recorded yet.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                    : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filteredSessions.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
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
                                        recordCreatedAt: r.createdAt.toLocal(),
                                      ),
                                )
                                .toList();
                        final sessionExpenses =
                            expensesProvider.expensesMain
                                .where(
                                  (e) => sessionMatchesRecord(
                                    session: session,
                                    recordSessionUuid: e.sessionUuid,
                                    recordCreatedAt: e.createdDate?.toLocal(),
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

                        return Card(
                          elevation: 1.5,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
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
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          session.departmentName ?? 'Main Shop',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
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
                                                    alpha: 0.16,
                                                  ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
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
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.play_circle_outline,
                                        size: 16,
                                        color: Colors.green,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Opened: ${_formatDateTime(session.openedAt)} • ${session.openedByName ?? 'Staff'}',
                                          style: const TextStyle(fontSize: 12),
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
                                                ? Colors.orange
                                                : Colors.red.shade400,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          session.closedAt != null
                                              ? 'Closed: ${_formatDateTime(session.closedAt!)} • ${session.closedByName ?? 'Staff'}'
                                              : 'Closed: Still Open',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 18),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _metricChip(
                                        'Sales (${sessionReceipts.length})',
                                        '$currency${NumberFormat('#,##0.##').format(totalSales)}',
                                      ),
                                      _metricChip(
                                        'Expenses (${sessionExpenses.length})',
                                        '$currency${NumberFormat('#,##0.##').format(totalExpenses)}',
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: Colors.grey,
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
        ],
      ),
    );
  }

  Widget _metricChip(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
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
        appBar: AppBar(
          title: Text(s.departmentName ?? 'Main Shop'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Sales'),
              Tab(text: 'Expenses'),
              Tab(text: 'Purchases'),
              Tab(text: 'Customer Accts'),
              Tab(text: 'Bookings'),
              Tab(text: 'Inventory'),
            ],
          ),
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              color: Colors.grey.withValues(alpha: 0.08),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Opened: ${_formatDateTime(s.openedAt)} by ${s.openedByName ?? 'Staff'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.closedAt != null
                        ? 'Closed: ${_formatDateTime(s.closedAt!)} by ${s.closedByName ?? 'Staff'}'
                        : 'Status: Still Open',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 4,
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
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildReceiptsTab(receipts, currency, fmt),
                  _buildExpensesTab(expenses, currency, fmt),
                  _buildPurchasesTab(purchases, currency, fmt),
                  _buildCustomerReceiptsTab(customerReceipts, currency, fmt),
                  _buildBookingsTab(bookings, currency, fmt),
                  _buildInventoryTab(inventoryUpdates),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(String label) => Center(
    child: Text(label, style: const TextStyle(color: Colors.grey)),
  );

  Widget _buildReceiptsTab(
    List<TempMainReceipt> list,
    String currency,
    NumberFormat fmt,
  ) {
    if (list.isEmpty) return _empty('No sales in this session');
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final r = list[i];
        return ListTile(
          title: Text(
            '${r.customerName?.isNotEmpty == true ? r.customerName : 'Walk-in'} • ${r.paymentMethod}',
          ),
          subtitle: Text(
            '${_formatDateTime(r.createdAt)} • ${r.staffName ?? ''}',
          ),
          trailing: Text(
            '$currency${fmt.format(r.getTotalRevenue())}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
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
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final e = list[i];
        return ListTile(
          title: Text(e.name),
          subtitle: Text(
            '${e.createdDate != null ? _formatDateTime(e.createdDate!) : ''} • ${e.creator ?? ''}',
          ),
          trailing: Text(
            '$currency${fmt.format(e.amount)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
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
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final p = list[i];
        return ListTile(
          title: Text(p.supplierName ?? 'Purchase'),
          subtitle: Text('${_formatDateTime(p.createdAt)} • ${p.staffName ?? ''}'),
          trailing: Text(
            '$currency${fmt.format(p.total ?? 0)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      },
    );
  }

  Widget _buildCustomerReceiptsTab(
    List<CustomerAccountReceipts> list,
    String currency,
    NumberFormat fmt,
  ) {
    if (list.isEmpty) return _empty('No customer account receipts in this session');
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final c = list[i];
        return ListTile(
          title: Text('${c.customerName ?? 'Customer'} • ${c.title ?? ''}'),
          subtitle: Text(
            '${c.createdAt != null ? _formatDateTime(c.createdAt!) : ''} • ${c.staffName ?? ''}',
          ),
          trailing: Text(
            '${c.isAdd ? '+' : '-'}$currency${fmt.format(c.amount ?? 0)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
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
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final b = list[i];
        return ListTile(
          title: Text('${b.roomName} • ${b.customerName ?? 'Guest'}'),
          subtitle: Text(_formatDateTime(b.createdAt)),
          trailing: Text(
            '$currency${fmt.format(b.amount)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      },
    );
  }

  Widget _buildInventoryTab(List<TempInventoryUpdateClass> list) {
    if (list.isEmpty) return _empty('No inventory updates in this session');
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final u = list[i];
        return ListTile(
          title: Text('${u.title} • ${u.itemName ?? ''}'),
          subtitle: Text(
            '${u.createdAt != null ? _formatDateTime(u.createdAt!) : ''} • ${u.staffName ?? ''}',
          ),
          trailing: Text('${u.oldValue ?? ''} → ${u.newValue ?? ''}'),
        );
      },
    );
  }
}
