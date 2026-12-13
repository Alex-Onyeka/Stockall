import 'package:intl/intl.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_customer_account_receipts/customer_account_receipts.dart';
import 'package:stockall/classes/temp_drafts/drafts.dart';
import 'package:stockall/classes/temp_expenses/temp_expenses_class.dart';
import 'package:stockall/classes/temp_inventory_updates/temp_inventory_update_class.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_production_folder/temp_materials_item_history/materials_item_history.dart';
import 'package:stockall/classes/temp_production_folder/temp_production_item_history/production_item_history.dart';
import 'package:stockall/classes/temp_production_folder/temp_production_materials_usage/production_materials_usage.dart';
import 'package:stockall/classes/temp_production_folder/temp_productions/production_record.dart';
import 'package:stockall/classes/temp_purchase/temp_purchase.dart';
import 'package:stockall/helpers/business_session_helper.dart';

enum SessionSortField {
  openedAt,
  closedAt,
  duration,
  department,
  status,
  openedBy,
  salesCount,
  salesRevenue,
  expensesTotal,
  netCashFlow,
  totalRecords,
}

enum SessionGroupBy {
  off('Off'),
  date('Date'),
  department('Department'),
  openedBy('Opened By'),
  status('Status');

  final String label;
  const SessionGroupBy(this.label);
}

enum SessionGroupSortField {
  name,
  sessionsCount,
  salesRevenue,
  expensesTotal,
  netCashFlow,
  totalRecords,
}

class SessionReportRow {
  final BusinessSession session;
  final String scopeLabel;
  final String departmentKey;
  final String statusLabel;
  final bool isOpen;
  final Duration duration;
  final String durationLabel;

  final List<TempMainReceipt> receipts;
  final List<TempInvoice> invoices;
  final List<Orders> orders;
  final List<TempExpensesClass> expenses;
  final List<TempPurchase> purchases;
  final List<BookingRecord> bookings;
  final List<ProductionRecord> productions;
  final List<ProductionMaterialsUsage> usages;
  final List<Drafts> drafts;
  final List<CustomerAccountReceipts> customerReceipts;
  final List<TempInventoryUpdateClass> inventoryUpdates;
  final List<MaterialsItemHistory> materialHistories;
  final List<ProductionItemHistory> productionHistories;

  final double salesRevenue;
  final double invoicesTotal;
  final double ordersTotal;
  final double expensesTotal;
  final double purchasesTotal;
  final double bookingsTotal;
  final double usagesCost;
  final int totalRecordsCount;
  final double netCashFlow;

  const SessionReportRow({
    required this.session,
    required this.scopeLabel,
    required this.departmentKey,
    required this.statusLabel,
    required this.isOpen,
    required this.duration,
    required this.durationLabel,
    required this.receipts,
    required this.invoices,
    required this.orders,
    required this.expenses,
    required this.purchases,
    required this.bookings,
    required this.productions,
    required this.usages,
    required this.drafts,
    required this.customerReceipts,
    required this.inventoryUpdates,
    required this.materialHistories,
    required this.productionHistories,
    required this.salesRevenue,
    required this.invoicesTotal,
    required this.ordersTotal,
    required this.expensesTotal,
    required this.purchasesTotal,
    required this.bookingsTotal,
    required this.usagesCost,
    required this.totalRecordsCount,
    required this.netCashFlow,
  });

  String get openedByLabel =>
      session.openedByName?.trim().isNotEmpty == true
          ? session.openedByName!
          : '—';

  String get closedByLabel =>
      isOpen
          ? 'Active'
          : (session.closedByName?.trim().isNotEmpty == true
              ? session.closedByName!
              : '—');
}

class SessionReportFilters {
  String search = '';
  String? departmentKey;
  String? status; // null, 'open', 'closed'
  String? openedBy;
  String? closedBy;
  double? minRevenue;
  double? maxRevenue;

  int get activeCount {
    int c = 0;
    if (departmentKey != null) c++;
    if (status != null) c++;
    if (openedBy != null) c++;
    if (closedBy != null) c++;
    if (minRevenue != null || maxRevenue != null) c++;
    return c;
  }

  void reset() {
    search = '';
    departmentKey = null;
    status = null;
    openedBy = null;
    closedBy = null;
    minRevenue = null;
    maxRevenue = null;
  }
}

class SessionReportTotals {
  final int sessionsCount;
  final int openCount;
  final int closedCount;
  final double salesRevenue;
  final int salesCount;
  final double expensesTotal;
  final int expensesCount;
  final double invoicesTotal;
  final int invoicesCount;
  final double purchasesTotal;
  final int purchasesCount;
  final double bookingsTotal;
  final int bookingsCount;
  final int ordersCount;
  final int productionsCount;
  final int usagesCount;
  final int totalRecordsCount;
  final double netCashFlow;
  final Duration avgDuration;

  const SessionReportTotals({
    required this.sessionsCount,
    required this.openCount,
    required this.closedCount,
    required this.salesRevenue,
    required this.salesCount,
    required this.expensesTotal,
    required this.expensesCount,
    required this.invoicesTotal,
    required this.invoicesCount,
    required this.purchasesTotal,
    required this.purchasesCount,
    required this.bookingsTotal,
    required this.bookingsCount,
    required this.ordersCount,
    required this.productionsCount,
    required this.usagesCount,
    required this.totalRecordsCount,
    required this.netCashFlow,
    required this.avgDuration,
  });
}

class SessionGroupRow {
  final String key;
  final String name;
  final int sessionsCount;
  final int openCount;
  final int closedCount;
  final int salesCount;
  final double salesRevenue;
  final double expensesTotal;
  final double netCashFlow;
  final int totalRecordsCount;
  final Duration totalDuration;

  const SessionGroupRow({
    required this.key,
    required this.name,
    required this.sessionsCount,
    required this.openCount,
    required this.closedCount,
    required this.salesCount,
    required this.salesRevenue,
    required this.expensesTotal,
    required this.netCashFlow,
    required this.totalRecordsCount,
    required this.totalDuration,
  });

  double get avgRevenue =>
      sessionsCount > 0 ? salesRevenue / sessionsCount : 0;
}

class SessionReportPage {
  final List<SessionReportRow> rows;
  final int page;
  final int totalPages;
  final int totalItems;
  final SessionReportTotals totals;

  const SessionReportPage({
    required this.rows,
    required this.page,
    required this.totalPages,
    required this.totalItems,
    required this.totals,
  });
}

class SessionGroupPage {
  final List<SessionGroupRow> groups;
  final int page;
  final int totalPages;
  final int totalItems;
  final SessionReportTotals totals;

  const SessionGroupPage({
    required this.groups,
    required this.page,
    required this.totalPages,
    required this.totalItems,
    required this.totals,
  });
}

class SessionReportBuilder {
  static const int pageSize = 50;

  static String formatDuration(Duration d) {
    final hrs = d.inHours;
    final mins = d.inMinutes % 60;
    if (hrs > 0) return '${hrs}h ${mins}m';
    return '${mins}m';
  }

  static List<SessionReportRow> buildRows({
    required List<BusinessSession> sessions,
    required bool manageDepartments,
    // Shop-wide sessions (false) take every department's records.
    required bool perDepartmentSessions,
    required List<TempMainReceipt> receipts,
    required List<TempInvoice> invoices,
    required List<Orders> orders,
    required List<TempExpensesClass> expenses,
    required List<TempPurchase> purchases,
    required List<BookingRecord> bookings,
    required List<ProductionRecord> productions,
    required List<ProductionMaterialsUsage> usages,
    required List<Drafts> drafts,
    required List<CustomerAccountReceipts> customerReceipts,
    required List<TempInventoryUpdateClass> inventoryUpdates,
    required List<MaterialsItemHistory> materialHistories,
    required List<ProductionItemHistory> productionHistories,
  }) {
    final now = DateTime.now();
    return sessions.map((s) {
      final isOpen = s.status == BusinessSessionStatus.open;
      final end = s.closedAt ?? now;
      final duration = end.difference(s.openedAt);
      final deptKey =
          (s.departmentUuid == null || s.departmentUuid!.isEmpty)
              ? '__MAIN__'
              : s.departmentUuid!;
      final scopeLabel = sessionScopeDisplayName(
        departmentUuid: s.departmentUuid,
        departmentName: s.departmentName,
        manageDepartments: manageDepartments,
      );

      bool matches(
        String? recSessionUuid,
        DateTime? recCreatedAt,
        String? recDeptUuid,
      ) {
        return sessionScopeMatchesRecord(
          session: s,
          recordSessionUuid: recSessionUuid,
          recordCreatedAt: recCreatedAt?.toLocal(),
          recordDepartmentUuid: recDeptUuid,
          perDepartmentSessions: perDepartmentSessions,
        );
      }

      bool matchesNoDeptModel(
        String? recSessionUuid,
        DateTime? recCreatedAt,
      ) {
        if (recSessionUuid != null && recSessionUuid.isNotEmpty) {
          return recSessionUuid == s.uuid;
        }
        final sDept = s.departmentUuid;
        if (sDept != null && sDept.isNotEmpty) return false;
        return sessionMatchesRecord(
          session: s,
          recordSessionUuid: null,
          recordCreatedAt: recCreatedAt?.toLocal(),
        );
      }

      final sReceipts =
          receipts
              .where(
                (r) => matches(
                  r.sessionUuid,
                  r.createdAt,
                  r.departmentUuidNew ?? r.departmentUuid?.toString(),
                ),
              )
              .toList();
      final sInvoices =
          invoices
              .where(
                (i) => matches(
                  i.sessionUuid,
                  i.createdAt,
                  i.departmentUuidNew ?? i.departmentUuid?.toString(),
                ),
              )
              .toList();
      final sOrders =
          orders
              .where(
                (o) => matches(
                  o.sessionUuid,
                  o.createdAt,
                  o.departmentUuid,
                ),
              )
              .toList();
      final sExpenses =
          expenses
              .where(
                (e) =>
                    !e.isStockPurchase &&
                    matches(
                      e.sessionUuid,
                      e.createdDate,
                      e.departmentUuid,
                    ),
              )
              .toList();
      final sPurchases =
          purchases
              .where(
                (p) => matches(
                  p.sessionUuid,
                  p.createdAt,
                  p.departmentUuid,
                ),
              )
              .toList();
      final sBookings =
          bookings
              .where(
                (b) => matches(
                  b.sessionUuid,
                  b.createdAt,
                  b.departmentUuid,
                ),
              )
              .toList();
      final sProductions =
          productions
              .where(
                (p) => matches(
                  p.sessionUuid,
                  p.createdAt,
                  p.departmentId,
                ),
              )
              .toList();
      final sUsages =
          usages
              .where(
                (u) => matches(
                  u.sessionUuid,
                  u.createdAt,
                  u.departmentUuid,
                ),
              )
              .toList();
      final sDrafts =
          drafts
              .where(
                (d) => matches(
                  d.sessionUuid,
                  d.createdAt,
                  d.departmentUuid,
                ),
              )
              .toList();
      final sCustReceipts =
          customerReceipts
              .where(
                (c) => matchesNoDeptModel(
                  c.sessionUuid,
                  c.createdAt,
                ),
              )
              .toList();
      final sInvUpdates =
          inventoryUpdates
              .where(
                (u) => matches(
                  u.sessionUuid,
                  u.createdAt,
                  u.departmentUuid,
                ),
              )
              .toList();
      final sMatHist =
          materialHistories
              .where(
                (h) => matchesNoDeptModel(
                  h.sessionUuid,
                  h.createdAt,
                ),
              )
              .toList();
      final sProdHist =
          productionHistories
              .where(
                (h) => matchesNoDeptModel(
                  h.sessionUuid,
                  h.createdAt,
                ),
              )
              .toList();

      final salesRev = sReceipts.fold<double>(
        0,
        (sum, r) => sum + r.getTotalRevenue(),
      );
      final invTotal = sInvoices.fold<double>(
        0,
        (sum, i) => sum + i.getTotalMainRevenueInvoice(),
      );
      final ordTotal = sOrders.fold<double>(
        0,
        (sum, o) => sum + (o.total ?? 0),
      );
      final expTotal = sExpenses.fold<double>(
        0,
        (sum, e) => sum + e.amount,
      );
      final purTotal = sPurchases.fold<double>(
        0,
        (sum, p) => sum + (p.total ?? 0),
      );
      // Cancelled and no-show bookings count what they kept.
      final bookTotal = sBookings.fold<double>(
        0,
        (sum, b) => sum + bookingSessionAmount(b),
      );
      final usageCost = sUsages.fold<double>(
        0,
        (sum, u) => sum + u.getTotalCost(),
      );
      final totalRecs =
          sReceipts.length +
          sInvoices.length +
          sOrders.length +
          sExpenses.length +
          sPurchases.length +
          sBookings.length +
          sProductions.length +
          sUsages.length +
          sDrafts.length +
          sCustReceipts.length +
          sInvUpdates.length +
          sMatHist.length +
          sProdHist.length;

      return SessionReportRow(
        session: s,
        scopeLabel: scopeLabel,
        departmentKey: deptKey,
        statusLabel: isOpen ? 'Open' : 'Closed',
        isOpen: isOpen,
        duration: duration.isNegative ? Duration.zero : duration,
        durationLabel: formatDuration(
          duration.isNegative ? Duration.zero : duration,
        ),
        receipts: sReceipts,
        invoices: sInvoices,
        orders: sOrders,
        expenses: sExpenses,
        purchases: sPurchases,
        bookings: sBookings,
        productions: sProductions,
        usages: sUsages,
        drafts: sDrafts,
        customerReceipts: sCustReceipts,
        inventoryUpdates: sInvUpdates,
        materialHistories: sMatHist,
        productionHistories: sProdHist,
        salesRevenue: salesRev,
        invoicesTotal: invTotal,
        ordersTotal: ordTotal,
        expensesTotal: expTotal,
        purchasesTotal: purTotal,
        bookingsTotal: bookTotal,
        usagesCost: usageCost,
        totalRecordsCount: totalRecs,
        netCashFlow: salesRev - expTotal,
      );
    }).toList();
  }

  static List<SessionReportRow> filterAndSort({
    required List<SessionReportRow> rows,
    required SessionReportFilters filters,
    required SessionSortField sortField,
    required bool ascending,
  }) {
    final q = filters.search.trim().toLowerCase();
    final filtered =
        rows.where((r) {
          if (filters.departmentKey != null &&
              r.departmentKey != filters.departmentKey) {
            return false;
          }
          if (filters.status != null && r.session.status != filters.status) {
            return false;
          }
          if (filters.openedBy != null &&
              r.openedByLabel != filters.openedBy) {
            return false;
          }
          if (filters.closedBy != null &&
              r.closedByLabel != filters.closedBy) {
            return false;
          }
          if (filters.minRevenue != null &&
              r.salesRevenue < filters.minRevenue!) {
            return false;
          }
          if (filters.maxRevenue != null &&
              r.salesRevenue > filters.maxRevenue!) {
            return false;
          }
          if (q.isNotEmpty) {
            final hay =
                '${r.scopeLabel} ${r.openedByLabel} ${r.closedByLabel} '
                        '${r.statusLabel} ${r.session.uuid}'
                    .toLowerCase();
            if (!hay.contains(q)) return false;
          }
          return true;
        }).toList();

    int cmp<T extends Comparable>(T a, T b) =>
        ascending ? a.compareTo(b) : b.compareTo(a);

    filtered.sort((a, b) {
      int c;
      switch (sortField) {
        case SessionSortField.openedAt:
          c = cmp(a.session.openedAt, b.session.openedAt);
        case SessionSortField.closedAt:
          final ca = a.session.closedAt ?? DateTime(9999);
          final cb = b.session.closedAt ?? DateTime(9999);
          c = cmp(ca, cb);
        case SessionSortField.duration:
          c = cmp(a.duration, b.duration);
        case SessionSortField.department:
          c = cmp(a.scopeLabel.toLowerCase(), b.scopeLabel.toLowerCase());
        case SessionSortField.status:
          c = cmp(a.statusLabel, b.statusLabel);
        case SessionSortField.openedBy:
          c = cmp(
            a.openedByLabel.toLowerCase(),
            b.openedByLabel.toLowerCase(),
          );
        case SessionSortField.salesCount:
          c = cmp(
            a.receipts.where((r) => !r.isBookingRefund).length,
            b.receipts.where((r) => !r.isBookingRefund).length,
          );
        case SessionSortField.salesRevenue:
          c = cmp(a.salesRevenue, b.salesRevenue);
        case SessionSortField.expensesTotal:
          c = cmp(a.expensesTotal, b.expensesTotal);
        case SessionSortField.netCashFlow:
          c = cmp(a.netCashFlow, b.netCashFlow);
        case SessionSortField.totalRecords:
          c = cmp(a.totalRecordsCount, b.totalRecordsCount);
      }
      if (c != 0) return c;
      return b.session.openedAt.compareTo(a.session.openedAt);
    });

    return filtered;
  }

  static SessionReportTotals computeTotals(List<SessionReportRow> rows) {
    int openCount = 0;
    int closedCount = 0;
    double salesRev = 0;
    int salesCount = 0;
    double expTotal = 0;
    int expCount = 0;
    double invTotal = 0;
    int invCount = 0;
    double purTotal = 0;
    int purCount = 0;
    double bookTotal = 0;
    int bookCount = 0;
    int ordCount = 0;
    int prodCount = 0;
    int usageCount = 0;
    int totalRecs = 0;
    int totalDurationMs = 0;

    for (final r in rows) {
      if (r.isOpen) {
        openCount++;
      } else {
        closedCount++;
      }
      salesRev += r.salesRevenue;
      salesCount += r.receipts.where((rec) => !rec.isBookingRefund).length;
      expTotal += r.expensesTotal;
      expCount += r.expenses.length;
      invTotal += r.invoicesTotal;
      invCount += r.invoices.length;
      purTotal += r.purchasesTotal;
      purCount += r.purchases.length;
      bookTotal += r.bookingsTotal;
      bookCount += r.bookings.length;
      ordCount += r.orders.length;
      prodCount += r.productions.length;
      usageCount += r.usages.length;
      totalRecs += r.totalRecordsCount;
      totalDurationMs += r.duration.inMilliseconds;
    }

    return SessionReportTotals(
      sessionsCount: rows.length,
      openCount: openCount,
      closedCount: closedCount,
      salesRevenue: salesRev,
      salesCount: salesCount,
      expensesTotal: expTotal,
      expensesCount: expCount,
      invoicesTotal: invTotal,
      invoicesCount: invCount,
      purchasesTotal: purTotal,
      purchasesCount: purCount,
      bookingsTotal: bookTotal,
      bookingsCount: bookCount,
      ordersCount: ordCount,
      productionsCount: prodCount,
      usagesCount: usageCount,
      totalRecordsCount: totalRecs,
      netCashFlow: salesRev - expTotal,
      avgDuration:
          rows.isNotEmpty
              ? Duration(milliseconds: totalDurationMs ~/ rows.length)
              : Duration.zero,
    );
  }

  static List<SessionGroupRow> buildGroups(
    List<SessionReportRow> rows,
    SessionGroupBy groupBy,
  ) {
    if (groupBy == SessionGroupBy.off) return const [];
    final map = <String, List<SessionReportRow>>{};
    final labels = <String, String>{};
    for (final r in rows) {
      final String key;
      final String label;
      switch (groupBy) {
        case SessionGroupBy.off:
          key = '';
          label = '';
        case SessionGroupBy.date:
          final d = r.session.openedAt.toLocal();
          key = DateFormat('yyyy-MM-dd').format(d);
          label = DateFormat('EEE, MMM d, yyyy').format(d);
        case SessionGroupBy.department:
          key = r.departmentKey;
          label = r.scopeLabel;
        case SessionGroupBy.openedBy:
          key = r.openedByLabel;
          label = r.openedByLabel;
        case SessionGroupBy.status:
          key = r.session.status;
          label = r.statusLabel;
      }
      labels[key] = label;
      (map[key] ??= []).add(r);
    }

    return map.entries.map((e) {
      final t = computeTotals(e.value);
      final totalDur = e.value.fold<Duration>(
        Duration.zero,
        (sum, r) => sum + r.duration,
      );
      return SessionGroupRow(
        key: e.key,
        name: labels[e.key] ?? e.key,
        sessionsCount: t.sessionsCount,
        openCount: t.openCount,
        closedCount: t.closedCount,
        salesCount: t.salesCount,
        salesRevenue: t.salesRevenue,
        expensesTotal: t.expensesTotal,
        netCashFlow: t.netCashFlow,
        totalRecordsCount: t.totalRecordsCount,
        totalDuration: totalDur,
      );
    }).toList();
  }

  static List<SessionGroupRow> sortGroups(
    List<SessionGroupRow> groups, {
    required SessionGroupSortField field,
    required bool ascending,
  }) {
    final copy = List<SessionGroupRow>.from(groups);
    int cmp<T extends Comparable>(T a, T b) =>
        ascending ? a.compareTo(b) : b.compareTo(a);
    copy.sort((a, b) {
      switch (field) {
        case SessionGroupSortField.name:
          return cmp(a.name.toLowerCase(), b.name.toLowerCase());
        case SessionGroupSortField.sessionsCount:
          return cmp(a.sessionsCount, b.sessionsCount);
        case SessionGroupSortField.salesRevenue:
          return cmp(a.salesRevenue, b.salesRevenue);
        case SessionGroupSortField.expensesTotal:
          return cmp(a.expensesTotal, b.expensesTotal);
        case SessionGroupSortField.netCashFlow:
          return cmp(a.netCashFlow, b.netCashFlow);
        case SessionGroupSortField.totalRecords:
          return cmp(a.totalRecordsCount, b.totalRecordsCount);
      }
    });
    return copy;
  }

  static SessionReportPage paginate(List<SessionReportRow> rows, int page) {
    final totals = computeTotals(rows);
    final totalPages =
        rows.isEmpty ? 1 : ((rows.length - 1) ~/ pageSize) + 1;
    final safePage = page.clamp(1, totalPages);
    final start = (safePage - 1) * pageSize;
    final end = (start + pageSize).clamp(0, rows.length);
    return SessionReportPage(
      rows: rows.sublist(start, end),
      page: safePage,
      totalPages: totalPages,
      totalItems: rows.length,
      totals: totals,
    );
  }

  static SessionGroupPage paginateGroups(
    List<SessionGroupRow> groups,
    int page,
    List<SessionReportRow> allRows,
  ) {
    final totals = computeTotals(allRows);
    final totalPages =
        groups.isEmpty ? 1 : ((groups.length - 1) ~/ pageSize) + 1;
    final safePage = page.clamp(1, totalPages);
    final start = (safePage - 1) * pageSize;
    final end = (start + pageSize).clamp(0, groups.length);
    return SessionGroupPage(
      groups: groups.sublist(start, end),
      page: safePage,
      totalPages: totalPages,
      totalItems: groups.length,
      totals: totals,
    );
  }
}
