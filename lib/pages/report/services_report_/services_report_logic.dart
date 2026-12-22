import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';

enum ServiceReportSortField {
  start,
  serviceName,
  customerName,
  serviceAmount,
  itemsAmount,
  totalAmount,
  paid,
  balance,
  createdAt,
}

enum ServiceReportGroupBy {
  off('None'),
  service('Service'),
  category('Category'),
  customer('Customer'),
  status('Status'),
  attendant('Attendant'),
  staff('Created By');

  final String label;
  const ServiceReportGroupBy(this.label);
}

enum ServiceReportPaymentFilter {
  all('All'),
  paid('Paid'),
  partial('Part Paid'),
  unpaid('Unpaid');

  final String label;
  const ServiceReportPaymentFilter(this.label);
}

enum ServiceAnalysisPeriod {
  today('Today'),
  thisWeek('This Week'),
  thisMonth('This Month'),
  thisYear('This Year'),
  allTime('All Time'),
  custom('Custom');

  final String label;
  const ServiceAnalysisPeriod(this.label);
}

class ServiceReportRow {
  final ServiceRecord record;
  final ServiceRecordMoney money;
  final ServiceRecordState state;
  final String stateLabel;
  final String customStatusLabel;
  final String categoryNames;
  final List<String> categoryUuids;
  final String departmentName;
  final int itemsCount;

  const ServiceReportRow({
    required this.record,
    required this.money,
    required this.state,
    required this.stateLabel,
    required this.customStatusLabel,
    required this.categoryNames,
    required this.categoryUuids,
    required this.departmentName,
    required this.itemsCount,
  });

  String get customerLabel =>
      record.customerName?.trim().isNotEmpty == true
          ? record.customerName!.trim()
          : 'Walk-in Customer';

  String? get customerAdditionalInfo =>
      record.customerAdditionalInfo?.trim().isNotEmpty == true
          ? record.customerAdditionalInfo!.trim()
          : null;

  String get staffLabel =>
      record.staffName?.trim().isNotEmpty == true
          ? record.staffName!.trim()
          : 'Unknown';

  // Who did it. Older bookings only have a name.
  String get attendantLabel => record.attendantLabel ?? 'No Attendant';

  String get attendantKey =>
      record.attendantUuid ??
      record.attendantUserId ??
      record.attendantLabel ??
      '';

  ServiceReportPaymentFilter get paymentStatus {
    if (money.owed <= 0.01) return ServiceReportPaymentFilter.paid;
    if (money.paid > 0.01) return ServiceReportPaymentFilter.partial;
    return ServiceReportPaymentFilter.unpaid;
  }
}

class ServiceReportFilters {
  String search = '';
  ServiceRecordState? state;
  String? serviceUuid;
  String? categoryUuid;
  // ServiceReportRow.attendantKey; '' is "No Attendant".
  String? attendantKey;
  ServiceReportPaymentFilter payment = ServiceReportPaymentFilter.all;

  bool get hasActive =>
      search.trim().isNotEmpty ||
      state != null ||
      serviceUuid != null ||
      categoryUuid != null ||
      attendantKey != null ||
      payment != ServiceReportPaymentFilter.all;

  void clear() {
    search = '';
    state = null;
    serviceUuid = null;
    categoryUuid = null;
    attendantKey = null;
    payment = ServiceReportPaymentFilter.all;
  }
}

class ServiceReportTotals {
  final int totalRecords;
  final int activeCount;
  final int upcomingCount;
  final int endedCount;
  final int cancelledCount;
  final int noShowCount;
  final double serviceRevenue;
  final double itemsRevenue;
  final double totalRevenue;
  final double totalPaid;
  final double unpaidBalance;

  const ServiceReportTotals({
    required this.totalRecords,
    required this.activeCount,
    required this.upcomingCount,
    required this.endedCount,
    required this.cancelledCount,
    this.noShowCount = 0,
    required this.serviceRevenue,
    required this.itemsRevenue,
    required this.totalRevenue,
    required this.totalPaid,
    required this.unpaidBalance,
  });

  double get collectionRate =>
      totalRevenue <= 0 ? 0.0 : (totalPaid / totalRevenue).clamp(0.0, 1.0);

  double get avgRecordValue =>
      totalRecords <= 0 ? 0.0 : totalRevenue / totalRecords;
}

class ServiceGroupBucket {
  final String key;
  final String label;
  final int count;
  final double revenue;
  final double paid;
  final double balance;

  const ServiceGroupBucket({
    required this.key,
    required this.label,
    required this.count,
    required this.revenue,
    required this.paid,
    required this.balance,
  });
}

class ServicesReportBuilder {
  static String stateLabel(ServiceRecordState state) =>
      serviceStateLabel(state);

  static DateTimeRange? resolveDateRange({
    required ServiceAnalysisPeriod period,
    required DateTime now,
    DateTimeRange? customRange,
  }) {
    final dayStart = DateTime(now.year, now.month, now.day);
    final dayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    switch (period) {
      case ServiceAnalysisPeriod.today:
        return DateTimeRange(start: dayStart, end: dayEnd);
      case ServiceAnalysisPeriod.thisWeek:
        final weekStart = dayStart.subtract(Duration(days: now.weekday - 1));
        return DateTimeRange(start: weekStart, end: dayEnd);
      case ServiceAnalysisPeriod.thisMonth:
        return DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: dayEnd,
        );
      case ServiceAnalysisPeriod.thisYear:
        return DateTimeRange(start: DateTime(now.year, 1, 1), end: dayEnd);
      case ServiceAnalysisPeriod.custom:
        return customRange;
      case ServiceAnalysisPeriod.allTime:
        return null;
    }
  }

  static List<ServiceReportRow> buildRows({
    required List<ServiceRecord> records,
    required Map<String, ServiceModel> servicesByUuid,
    required ServiceRecordMoney Function(ServiceRecord) moneyOf,
    required int Function(String) itemsCountOf,
    required Map<String, String> categoryNames,
    required Map<String, String> departmentNames,
    DateTime? now,
    DateTimeRange? range,
  }) {
    final current = now ?? DateTime.now();
    final rows = <ServiceReportRow>[];

    for (final rec in records) {
      if (range != null) {
        final startOfRange = DateTime(
          range.start.year,
          range.start.month,
          range.start.day,
        );
        final endOfRange = DateTime(
          range.end.year,
          range.end.month,
          range.end.day,
          23,
          59,
          59,
          999,
        );
        if (rec.start.isBefore(startOfRange) || rec.start.isAfter(endOfRange)) {
          continue;
        }
      }

      final svc = servicesByUuid[rec.serviceUuid];
      final catUuids = svc?.categories ?? const <String>[];
      final catNamesList =
          catUuids
              .map((u) => categoryNames[u])
              .whereType<String>()
              .where((s) => s.isNotEmpty)
              .toList();
      final state = serviceRecordStateOf(rec, now: current);
      final customStatus =
          rec.serviceStatus != null
              ? serviceStatusDefinition(rec.serviceStatus!, rec.serviceUuid).label
              : '-';

      rows.add(
        ServiceReportRow(
          record: rec,
          money: moneyOf(rec),
          state: state,
          stateLabel: stateLabel(state),
          customStatusLabel: customStatus,
          categoryNames:
              catNamesList.isEmpty ? 'Uncategorized' : catNamesList.join(', '),
          categoryUuids: catUuids,
          departmentName:
              rec.departmentName?.isNotEmpty == true
                  ? rec.departmentName!
                  : (departmentNames[rec.departmentUuid] ?? 'Unassigned'),
          itemsCount: itemsCountOf(rec.uuid),
        ),
      );
    }

    return rows;
  }

  // The attendants on [rows], by key, for the filter: by name, with
  // "No Attendant" last.
  static List<(String, String)> attendantOptions(List<ServiceReportRow> rows) {
    final names = {for (final r in rows) r.attendantKey: r.attendantLabel};
    return [for (final e in names.entries) (e.key, e.value)]..sort((a, b) {
      if (a.$1.isEmpty != b.$1.isEmpty) return a.$1.isEmpty ? 1 : -1;
      return a.$2.toLowerCase().compareTo(b.$2.toLowerCase());
    });
  }

  static List<ServiceReportRow> applyFilters(
    List<ServiceReportRow> rows,
    ServiceReportFilters filters,
  ) {
    final q = filters.search.trim().toLowerCase();
    return rows.where((r) {
      if (q.isNotEmpty) {
        final hit =
            r.record.serviceName.toLowerCase().contains(q) ||
            r.customerLabel.toLowerCase().contains(q) ||
            (r.customerAdditionalInfo?.toLowerCase().contains(q) ?? false) ||
            r.categoryNames.toLowerCase().contains(q) ||
            r.staffLabel.toLowerCase().contains(q) ||
            (r.record.attendantLabel?.toLowerCase().contains(q) ?? false);
        if (!hit) return false;
      }
      if (filters.state != null && r.state != filters.state) return false;
      if (filters.serviceUuid != null &&
          r.record.serviceUuid != filters.serviceUuid) {
        return false;
      }
      if (filters.categoryUuid != null &&
          !r.categoryUuids.contains(filters.categoryUuid)) {
        return false;
      }
      if (filters.attendantKey != null &&
          r.attendantKey != filters.attendantKey) {
        return false;
      }
      if (filters.payment != ServiceReportPaymentFilter.all &&
          r.paymentStatus != filters.payment) {
        return false;
      }
      return true;
    }).toList();
  }

  static List<ServiceReportRow> sortRows(
    List<ServiceReportRow> rows, {
    required ServiceReportSortField field,
    required bool ascending,
  }) {
    final copy = List<ServiceReportRow>.from(rows);
    int cmp(ServiceReportRow a, ServiceReportRow b) {
      switch (field) {
        case ServiceReportSortField.start:
          return a.record.start.compareTo(b.record.start);
        case ServiceReportSortField.serviceName:
          return a.record.serviceName.toLowerCase().compareTo(
            b.record.serviceName.toLowerCase(),
          );
        case ServiceReportSortField.customerName:
          return a.customerLabel.toLowerCase().compareTo(
            b.customerLabel.toLowerCase(),
          );
        case ServiceReportSortField.serviceAmount:
          return a.money.serviceAmount.compareTo(b.money.serviceAmount);
        case ServiceReportSortField.itemsAmount:
          return a.money.itemsTotal.compareTo(b.money.itemsTotal);
        case ServiceReportSortField.totalAmount:
          return a.money.total.compareTo(b.money.total);
        case ServiceReportSortField.paid:
          return a.money.paid.compareTo(b.money.paid);
        case ServiceReportSortField.balance:
          return a.money.owed.compareTo(b.money.owed);
        case ServiceReportSortField.createdAt:
          return a.record.createdAt.compareTo(b.record.createdAt);
      }
    }

    copy.sort((a, b) => ascending ? cmp(a, b) : -cmp(a, b));
    return copy;
  }

  static ServiceReportTotals computeTotals(List<ServiceReportRow> rows) {
    int active = 0, upcoming = 0, ended = 0, cancelled = 0, noShow = 0;
    double svcRev = 0, itemsRev = 0, totalRev = 0, paid = 0, bal = 0;

    for (final r in rows) {
      switch (r.state) {
        case ServiceRecordState.active:
          active++;
          break;
        case ServiceRecordState.upcoming:
          upcoming++;
          break;
        case ServiceRecordState.ended:
          ended++;
          break;
        case ServiceRecordState.cancelled:
          cancelled++;
          break;
        case ServiceRecordState.noShow:
          noShow++;
          break;
      }
      // The money of a cancelled booking or a no-show is what was kept of
      // it (serviceRecordMoneyOf).
      svcRev += r.money.serviceAmount + r.money.extraServicesTotal;
      itemsRev += r.money.itemsTotal;
      totalRev += r.money.total;
      paid += r.money.paid;
      bal += r.money.owed;
    }

    return ServiceReportTotals(
      totalRecords: rows.length,
      activeCount: active,
      upcomingCount: upcoming,
      endedCount: ended,
      cancelledCount: cancelled,
      noShowCount: noShow,
      serviceRevenue: svcRev,
      itemsRevenue: itemsRev,
      totalRevenue: totalRev,
      totalPaid: paid,
      unpaidBalance: bal,
    );
  }

  static List<ServiceGroupBucket> groupSummaries(
    List<ServiceReportRow> rows,
    ServiceReportGroupBy groupBy,
  ) {
    final map = <String, List<ServiceReportRow>>{};
    final labels = <String, String>{};

    for (final r in rows) {
      // Cancelled or a no-show with nothing kept: no money to group.
      if (r.record.isCalledOff &&
          r.money.total <= 0.01 &&
          groupBy != ServiceReportGroupBy.status) {
        continue;
      }
      String key;
      String label;
      switch (groupBy) {
        case ServiceReportGroupBy.service:
          key = r.record.serviceUuid;
          label = r.record.serviceName;
          break;
        case ServiceReportGroupBy.category:
          key = r.categoryNames;
          label = r.categoryNames;
          break;
        case ServiceReportGroupBy.customer:
          key = r.record.customerUuid ?? r.customerLabel;
          label = r.customerLabel;
          break;
        case ServiceReportGroupBy.status:
          key = r.state.name;
          label = r.stateLabel;
          break;
        case ServiceReportGroupBy.attendant:
          key = r.attendantKey;
          label = r.attendantLabel;
          break;
        case ServiceReportGroupBy.staff:
          key = r.record.staffId ?? r.staffLabel;
          label = r.staffLabel;
          break;
        case ServiceReportGroupBy.off:
          key = 'all';
          label = 'All';
          break;
      }
      map.putIfAbsent(key, () => []).add(r);
      labels[key] = label;
    }

    final buckets =
        map.entries.map((e) {
          final t = computeTotals(e.value);
          return ServiceGroupBucket(
            key: e.key,
            label: labels[e.key] ?? e.key,
            count: e.value.length,
            revenue: t.totalRevenue,
            paid: t.totalPaid,
            balance: t.unpaidBalance,
          );
        }).toList()..sort((a, b) => b.revenue.compareTo(a.revenue));

    return buckets;
  }

  static ReportExportSpec buildTableExportSpec({
    required List<ServiceReportRow> rows,
    required String rangeLabel,
    DateTimeRange? range,
  }) {
    final columns = <ExportColumn<ServiceReportRow>>[
      ExportColumn(
        id: 'service',
        label: 'Service',
        value: (r) => r.record.serviceName,
        width: 2.0,
      ),
      ExportColumn(
        id: 'customer',
        label: 'Customer',
        value: (r) => r.customerLabel,
        width: 1.8,
      ),
      ExportColumn(
        id: 'customer_additional_info',
        label: 'Additional Info',
        value: (r) => r.customerAdditionalInfo ?? '',
        width: 1.8,
        inPdf: false,
      ),
      ExportColumn(
        id: 'attendant',
        label: 'Attendant',
        value: (r) => r.attendantLabel,
        width: 1.5,
      ),
      ExportColumn(
        id: 'state',
        label: 'State',
        value: (r) => r.stateLabel,
        width: 1.2,
      ),
      ExportColumn(
        id: 'status',
        label: 'Status',
        value: (r) => r.customStatusLabel,
        width: 1.3,
        inPdf: false,
      ),
      ExportColumn(
        id: 'service_amt',
        label: 'Service',
        format: ExportFormat.money,
        value: (r) => r.money.serviceAmount + r.money.extraServicesTotal,
        width: 1.4,
      ),
      ExportColumn(
        id: 'items_amt',
        label: 'Items',
        format: ExportFormat.money,
        value: (r) => r.money.itemsTotal,
        width: 1.3,
        inPdf: false,
      ),
      ExportColumn(
        id: 'total',
        label: 'Total',
        format: ExportFormat.money,
        value: (r) => r.money.total,
        width: 1.5,
      ),
      ExportColumn(
        id: 'paid',
        label: 'Paid',
        format: ExportFormat.money,
        value: (r) => r.money.paid,
        width: 1.5,
      ),
      ExportColumn(
        id: 'balance',
        label: 'Balance',
        format: ExportFormat.money,
        value: (r) => r.money.owed,
        width: 1.5,
      ),
    ];

    Map<String, Object?> totalsFor(List<ServiceReportRow> subset) {
      final t = computeTotals(subset);
      return {
        'service_amt': t.serviceRevenue,
        'items_amt': t.itemsRevenue,
        'total': t.totalRevenue,
        'paid': t.totalPaid,
        'balance': t.unpaidBalance,
      };
    }

    return ReportExportSpec(
      reportName: 'Services Table Report',
      fileSlug: 'services_table_report',
      period: ExportPeriod(
        label: rangeLabel,
        start: range?.start,
        end: range?.end,
      ),
      gate: ReportPrintGate.generalReport,
      sections: [
        ExportTableSection<ServiceReportRow>(
          title: 'Service Records',
          columns: columns,
          rows: rows,
          totalsFor: totalsFor,
          roll: const RollLayout(
            cols58: ['service', 'total'],
            cols80: ['service', 'customer', 'total'],
            sub58: ['customer', 'state', 'balance'],
            sub80: ['state', 'paid', 'balance'],
          ),
        ),
      ],
    );
  }
}
