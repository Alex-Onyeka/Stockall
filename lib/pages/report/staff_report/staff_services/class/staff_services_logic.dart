import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_quantity_label.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/pages/report/components/report_pager.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/class/staff_report_table_logic.dart';

// Services by Staff: what each staff member (or sub-staff) did in a
// period, per service. Opened from the Staff Report.
//
// Counted: every sold service line (soldServiceLines) that wasn't
// Cancelled or a No Show, on its appointment's date, or on the sale's
// date when it has none. An order counts once it is delivered.

/// Filter key of the services saved without a status, and of the
/// sales in no department.
const String staffServicesNoneKey = '__none__';

const String staffServicesUnassignedLabel = 'Unassigned';

/// Loaded data, as the providers hold it.
class StaffServicesSource {
  final List<TempMainReceipt> receipts;
  final List<TempInvoice> invoices;

  /// People's names as they are now, by [appointmentStaffKey].
  final Map<String, String> staffNames;

  /// Invoices of other shops are left out. Null keeps them all.
  final int? shopId;

  const StaffServicesSource({
    required this.receipts,
    this.invoices = const [],
    this.staffNames = const {},
    this.shopId,
  });
}

/// One service somebody did.
class StaffServiceLine {
  final SoldServiceLine sold;

  /// [appointmentStaffKey]: [unassignedStaffFilter] without a person.
  final String staffKey;
  final String staffName;

  /// The part of [value] its invoice still owes. 0 on receipts.
  final double unpaid;

  const StaffServiceLine({
    required this.sold,
    required this.staffKey,
    required this.staffName,
    required this.unpaid,
  });

  bool get isUnassigned => staffKey == unassignedStaffFilter;

  String get serviceKey => sold.line.serviceUuid ?? '';
  String get serviceName => sold.serviceName.trim();
  double get quantity => sold.line.quantity;
  String? get unit => sold.line.unit;
  double get value => sold.amount;
  String get statusKey => sold.status ?? staffServicesNoneKey;

  String get departmentKey {
    final uuid =
        sold.receipt?.departmentUuidNew ?? sold.invoice?.departmentUuidNew;
    return uuid == null || uuid.trim().isEmpty
        ? staffServicesNoneKey
        : uuid.trim();
  }

  String get departmentName {
    final name = sold.receipt?.departmentName ?? sold.invoice?.departmentName;
    return departmentKey == staffServicesNoneKey ||
            name == null ||
            name.trim().isEmpty
        ? 'No Department'
        : name.trim();
  }

  /// An appointment's local date. Null without an appointment.
  DateTime? get appointmentDate {
    final start = sold.line.scheduledStart?.toLocal();
    return start == null ? null : DateTime(start.year, start.month, start.day);
  }

  bool inPeriod(ReceiptsReportPeriod period) {
    if (period.isAllTime) return true;
    final day = appointmentDate;
    if (day == null) return period.contains(sold.date);
    return !day.isBefore(period.start!) &&
        !day.isAfter(period.end ?? period.start!);
  }
}

/// One service of one person, in one unit: a service whose unit was
/// changed gives a row for each.
class StaffServiceTotal {
  final String name;
  final String? unit;
  final int count;
  final double quantity;
  final double value;
  final double unpaid;

  const StaffServiceTotal({
    required this.name,
    required this.unit,
    required this.count,
    required this.quantity,
    required this.value,
    required this.unpaid,
  });

  String get quantityLabel => serviceQuantityLabel(quantity, unit);
}

/// One person's row.
class StaffServicesRow {
  final String key;
  final String name;
  final List<StaffServiceTotal> services;

  const StaffServicesRow({
    required this.key,
    required this.name,
    required this.services,
  });

  bool get isUnassigned => key == unassignedStaffFilter;

  int get count => services.fold(0, (sum, s) => sum + s.count);
  double get quantity => services.fold(0, (sum, s) => sum + s.quantity);
  double get value => services.fold(0, (sum, s) => sum + s.value);
  double get unpaid => services.fold(0, (sum, s) => sum + s.unpaid);
}

class StaffServicesTotals {
  final int staff;
  final int count;
  final double quantity;
  final double value;
  final double unpaid;

  const StaffServicesTotals({
    required this.staff,
    required this.count,
    required this.quantity,
    required this.value,
    required this.unpaid,
  });

  factory StaffServicesTotals.of(Iterable<StaffServicesRow> rows) =>
      StaffServicesTotals(
        staff: rows.where((r) => !r.isUnassigned).length,
        count: rows.fold(0, (sum, r) => sum + r.count),
        quantity: rows.fold(0, (sum, r) => sum + r.quantity),
        value: rows.fold(0, (sum, r) => sum + r.value),
        unpaid: rows.fold(0, (sum, r) => sum + r.unpaid),
      );
}

class StaffServicesFilters {
  /// In the staff or service name.
  String search;
  String? staffKey;
  String? serviceKey;
  String? statusKey;
  String? departmentKey;

  StaffServicesFilters({
    this.search = '',
    this.staffKey,
    this.serviceKey,
    this.statusKey,
    this.departmentKey,
  });

  int get activeCount =>
      [staffKey, serviceKey, statusKey, departmentKey].nonNulls.length;

  bool get hasAnything => activeCount > 0 || search.trim().isNotEmpty;

  void clearAll() {
    search = '';
    staffKey = null;
    serviceKey = null;
    statusKey = null;
    departmentKey = null;
  }

  bool matches(StaffServiceLine line) {
    if (staffKey != null && line.staffKey != staffKey) return false;
    if (serviceKey != null && line.serviceKey != serviceKey) return false;
    if (statusKey != null && line.statusKey != statusKey) return false;
    if (departmentKey != null && line.departmentKey != departmentKey) {
      return false;
    }
    final query = search.trim().toLowerCase();
    return query.isEmpty ||
        line.staffName.toLowerCase().contains(query) ||
        line.serviceName.toLowerCase().contains(query);
  }
}

enum StaffServicesSortField { name, count, quantity, value, unpaid }

class StaffServicesPageData {
  final List<StaffServicesRow> rows;
  final int totalCount;
  final int page;
  final int totalPages;

  const StaffServicesPageData({
    required this.rows,
    required this.totalCount,
    required this.page,
    required this.totalPages,
  });

  int get firstIndex =>
      totalCount == 0 ? 0 : (page - 1) * staffReportPageSize + 1;
  int get lastIndex =>
      totalCount == 0 ? 0 : (page - 1) * staffReportPageSize + rows.length;
}

class StaffServices {
  /// Every service the user may see, before the period and filters.
  ///
  /// Departments are scoped as on the Staff Report. Without View All
  /// Transactions, only the services assigned to the user show,
  /// whoever made the sale.
  static List<StaffServiceLine> lines({
    required StaffServicesSource source,
    required StaffReportAccess access,
  }) {
    // The department rule alone: a sale someone else made can hold
    // the user's service.
    final scope = StaffReportAccess(
      departmentsEnabled: access.departmentsEnabled,
      canViewAllDepartments: access.canViewAllDepartments,
      currentDepartmentUuid: access.currentDepartmentUuid,
      canViewAllTransactions: true,
      currentUserId: access.currentUserId,
      showOrders: access.showOrders,
      showPurchases: access.showPurchases,
      showExpenses: access.showExpenses,
      canPickDate: access.canPickDate,
    );
    final own = '${ServiceStaffType.realUser.value}:${access.currentUserId}';
    final paid = <String, double>{};
    for (final receipt in source.receipts) {
      final invoice = receipt.invoiceUuid;
      if (invoice == null) continue;
      paid[invoice] = (paid[invoice] ?? 0) + receipt.getTotalRevenue();
    }
    double unpaidShare(TempInvoice invoice) {
      final total = invoice.getTotalMainRevenueInvoice();
      // Money kept on a cancelled service is paid already, and is not
      // part of what the other services cost.
      final open = total - invoiceKept(invoice.items ?? const []);
      if (open <= 0.005) return 0;
      return ((total - (paid[invoice.uuid] ?? 0)) / open).clamp(0.0, 1.0);
    }

    final sold =
        soldServiceLines(
          receipts: scope.scopeReceipts(source.receipts),
          invoices: scope.scopeInvoices([
            for (final invoice in source.invoices)
              if (source.shopId == null || invoice.shopId == source.shopId)
                invoice,
          ]),
        ).where((line) => line.countsAsSold).toList();

    // Newest sale first, so a name no longer in the shop is the last
    // one it was saved with.
    final savedNames = <String, String>{};
    for (final line in sold) {
      final name = line.line.staffDisplayName ?? '';
      if (name.isNotEmpty) {
        savedNames.putIfAbsent(appointmentStaffKey(line.line), () => name);
      }
    }
    final out = <StaffServiceLine>[];
    for (final line in sold) {
      final key = appointmentStaffKey(line.line);
      if (!access.canViewAllTransactions && key != own) continue;
      final invoice = line.invoice;
      out.add(
        StaffServiceLine(
          sold: line,
          staffKey: key,
          staffName:
              key == unassignedStaffFilter
                  ? staffServicesUnassignedLabel
                  : source.staffNames[key] ?? savedNames[key] ?? 'Not Set',
          unpaid: invoice == null ? 0 : line.amount * unpaidShare(invoice),
        ),
      );
    }
    return out;
  }

  /// One row per person, Unassigned last whatever the sort.
  static List<StaffServicesRow> rows(
    Iterable<StaffServiceLine> lines, {
    StaffServicesSortField sortField = StaffServicesSortField.name,
    bool ascending = true,
  }) {
    final byStaff = <String, List<StaffServiceLine>>{};
    for (final line in lines) {
      byStaff.putIfAbsent(line.staffKey, () => []).add(line);
    }
    final out = [
      for (final entry in byStaff.entries)
        StaffServicesRow(
          key: entry.key,
          name: entry.value.first.staffName,
          services: _services(entry.value),
        ),
    ];
    int compare(StaffServicesRow a, StaffServicesRow b) {
      if (a.isUnassigned != b.isUnassigned) return a.isUnassigned ? 1 : -1;
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      final c = switch (sortField) {
        StaffServicesSortField.name => byName,
        StaffServicesSortField.count => a.count.compareTo(b.count),
        StaffServicesSortField.quantity => a.quantity.compareTo(b.quantity),
        StaffServicesSortField.value => a.value.compareTo(b.value),
        StaffServicesSortField.unpaid => a.unpaid.compareTo(b.unpaid),
      };
      if (c != 0) return ascending ? c : -c;
      return byName != 0 ? byName : a.key.compareTo(b.key);
    }

    return out..sort(compare);
  }

  /// Highest value first.
  static List<StaffServiceTotal> _services(List<StaffServiceLine> lines) {
    final groups = <(String, String), List<StaffServiceLine>>{};
    for (final line in lines) {
      final unit = serviceUnitLabel(1, line.unit).toLowerCase();
      groups.putIfAbsent((line.serviceKey, unit), () => []).add(line);
    }
    double sum(
      List<StaffServiceLine> group,
      double Function(StaffServiceLine line) of,
    ) => group.fold(0, (total, line) => total + of(line));
    return [
      for (final group in groups.values)
        StaffServiceTotal(
          name: group.first.serviceName,
          unit: group.first.unit,
          count: group.length,
          quantity: sum(group, (l) => l.quantity),
          value: sum(group, (l) => l.value),
          unpaid: sum(group, (l) => l.unpaid),
        ),
    ]..sort((a, b) {
      final c = b.value.compareTo(a.value);
      return c != 0
          ? c
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  static StaffServicesPageData paginate(
    List<StaffServicesRow> rows,
    int requestedPage,
  ) {
    final bounds = reportPageBounds(
      rows.length,
      requestedPage,
      pageSize: staffReportPageSize,
    );
    return StaffServicesPageData(
      rows: rows.isEmpty ? [] : rows.sublist(bounds.start, bounds.end),
      totalCount: rows.length,
      page: bounds.page,
      totalPages: bounds.pages,
    );
  }

  /// The choices of one filter, by name: those on [lines], so a pick
  /// always has rows. [last] (Unassigned, None) comes at the end.
  static Map<String, String> options(
    Iterable<StaffServiceLine> lines, {
    required String Function(StaffServiceLine line) key,
    required String Function(StaffServiceLine line) label,
    String? last,
  }) {
    final names = <String, String>{};
    for (final line in lines) {
      names.putIfAbsent(key(line), () => label(line));
    }
    final keys =
        names.keys.toList()..sort((a, b) {
          if ((a == last) != (b == last)) return a == last ? 1 : -1;
          return names[a]!.toLowerCase().compareTo(names[b]!.toLowerCase());
        });
    return {for (final k in keys) k: names[k]!};
  }
}
