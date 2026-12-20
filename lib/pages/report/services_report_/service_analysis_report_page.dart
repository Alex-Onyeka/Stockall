import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/export/report_export_button.dart';
import 'package:stockall/pages/report/services_report_/service_table_report_page.dart';
import 'package:stockall/pages/report/services_report_/services_report_logic.dart';
import 'package:stockall/pages/services/components/service_record_badge.dart';
import 'package:stockall/services/report_access.dart';

class ServiceAnalysisReportPage extends StatefulWidget {
  const ServiceAnalysisReportPage({super.key});

  @override
  State<ServiceAnalysisReportPage> createState() =>
      _ServiceAnalysisReportPageState();
}

class _ServiceAnalysisReportPageState
    extends State<ServiceAnalysisReportPage> {
  bool _loading = true;
  ServiceAnalysisPeriod _period =
      ServiceAnalysisPeriod.thisMonth;
  DateTimeRange? _customRange;
  // 0: Service, 1: Category, 2: Customer, 3: Attendant, 4: Created By
  int _distribTab = 0;
  List<ServiceReportRow> _rows = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _load(refresh: true),
    );
  }

  DateTimeRange? get _resolvedRange =>
      ServicesReportBuilder.resolveDateRange(
        period: _period,
        now: resolveBusinessDate(DateTime.now()),
        customRange: _customRange,
      );

  String get _rangeLabel {
    if (_period == ServiceAnalysisPeriod.allTime)
      return 'All Time';
    final r = _resolvedRange;
    if (r == null) return _period.label;
    if (formatDateTime(r.start) == formatDateTime(r.end)) {
      return formatDateTime(r.start);
    }
    return '${formatDateTime(r.start)} - ${formatDateTime(r.end)}';
  }

  Future<void> _load({required bool refresh}) async {
    setState(() => _loading = true);
    try {
      if (refresh && mounted) {
        await RefreshFunctions(context).getServicesData();
      }
      if (!mounted) return;
      final servicesProv = returnServicesProvider();
      final recordsProv = returnServiceRecordsProvider();
      final catProv = returnServiceCategoriesProvider();
      final deptProv = returnDepartmentProvider();

      final servicesByUuid = {
        for (final s in servicesProv.services) s.uuid: s,
      };
      final catNames = {
        for (final c in catProv.categoriesMain)
          c.uuid: c.name,
      };
      final deptNames = {
        for (final d in deptProv.departments)
          d.uuid: d.name,
      };

      _rows = ServicesReportBuilder.buildRows(
        records: recordsProv.records(),
        servicesByUuid: servicesByUuid,
        moneyOf: recordsProv.moneyOf,
        itemsCountOf:
            (uuid) =>
                recordsProv.ordersForRecord(uuid).length,
        categoryNames: catNames,
        departmentNames: deptNames,
        range: _resolvedRange,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectPeriod(
    ServiceAnalysisPeriod period,
  ) async {
    if (period == ServiceAnalysisPeriod.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020, 1, 1),
        lastDate: DateTime(2035, 12, 31),
        initialDateRange:
            _customRange ??
            DateTimeRange(
              start: DateTime.now().subtract(
                const Duration(days: 30),
              ),
              end: DateTime.now(),
            ),
      );
      if (picked == null || !mounted) return;
      setState(() {
        _period = ServiceAnalysisPeriod.custom;
        _customRange = picked;
      });
    } else {
      setState(() => _period = period);
    }
    _load(refresh: false);
  }

  ServiceReportGroupBy get _groupBy {
    switch (_distribTab) {
      case 1:
        return ServiceReportGroupBy.category;
      case 2:
        return ServiceReportGroupBy.customer;
      case 3:
        return ServiceReportGroupBy.attendant;
      case 4:
        return ServiceReportGroupBy.staff;
      default:
        return ServiceReportGroupBy.service;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.services)) {
      return const ReportAccessDenied();
    }
    final theme = returnTheme(context);
    final primary = theme.lightModeColor.prColor300;
    final totals = ServicesReportBuilder.computeTotals(
      _rows,
    );
    final topServices =
        ServicesReportBuilder.groupSummaries(
          _rows,
          ServiceReportGroupBy.service,
        ).take(6).toList();
    final distribBuckets =
        ServicesReportBuilder.groupSummaries(
          _rows,
          _groupBy,
        );

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: appBar(
        context: context,
        title: 'Service Analysis Report',
        widget: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: () => _load(refresh: true),
              icon: const Icon(Icons.refresh, size: 20),
            ),
            ReportExportButton(
              iconOnly: true,
              buildSpec:
                  () =>
                      ServicesReportBuilder.buildTableExportSpec(
                        rows: _rows,
                        rangeLabel: _rangeLabel,
                        range: _resolvedRange,
                      ),
            ),
          ],
        ),
      ),
      body:
          _loading
              ? const Center(
                child: CircularProgressIndicator(),
              )
              : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 1080,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,
                      spacing: 16,
                      children: [
                        // Period Selector
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            spacing: 8,
                            children:
                                ServiceAnalysisPeriod.values.map((
                                  p,
                                ) {
                                  final selected =
                                      _period == p;
                                  return ChoiceChip(
                                    label: Text(
                                      p ==
                                                  ServiceAnalysisPeriod
                                                      .custom &&
                                              selected
                                          ? _rangeLabel
                                          : p.label,
                                    ),
                                    selected: selected,
                                    selectedColor: primary
                                        .withValues(
                                          alpha: 0.16,
                                        ),
                                    labelStyle: TextStyle(
                                      color:
                                          selected
                                              ? primary
                                              : Colors
                                                  .grey
                                                  .shade700,
                                      fontWeight:
                                          selected
                                              ? FontWeight
                                                  .bold
                                              : FontWeight
                                                  .normal,
                                    ),
                                    onSelected:
                                        (_) =>
                                            _selectPeriod(
                                              p,
                                            ),
                                  );
                                }).toList(),
                          ),
                        ),

                        if (_rows.isEmpty)
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(
                                  vertical: 40,
                                ),
                            child: EmptyWidgetDisplayOnly(
                              title: 'No Service Data',
                              subText:
                                  'No service records found for "$_rangeLabel".',
                              icon: Icons.bar_chart_rounded,
                              theme: theme,
                              height: 35,
                            ),
                          )
                        else ...[
                          // Executive KPI Grid
                          LayoutBuilder(
                            builder: (ctx, c) {
                              final cols =
                                  c.maxWidth > 760
                                      ? 3
                                      : c.maxWidth > 460
                                      ? 2
                                      : 1;
                              final cardWidth =
                                  (c.maxWidth -
                                      (cols - 1) * 12) /
                                  cols;
                              return Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  _AnalysisKpiCard(
                                    width: cardWidth,
                                    icon:
                                        Icons
                                            .attach_money_rounded,
                                    label: 'Total Revenue',
                                    value: formatMoneyBig(
                                      amount:
                                          totals
                                              .totalRevenue,
                                      context: context,
                                    ),
                                    sub:
                                        'Services: ${formatMoneyMid(amount: totals.serviceRevenue, context: context)} · Items: ${formatMoneyMid(amount: totals.itemsRevenue, context: context)}',
                                    color: primary,
                                  ),
                                  _AnalysisKpiCard(
                                    width: cardWidth,
                                    icon:
                                        Icons
                                            .check_circle_outline,
                                    label:
                                        'Amount Collected',
                                    value: formatMoneyBig(
                                      amount:
                                          totals.totalPaid,
                                      context: context,
                                    ),
                                    sub:
                                        'Collection rate: ${(totals.collectionRate * 100).toStringAsFixed(1)}%',
                                    color:
                                        Colors
                                            .green
                                            .shade700,
                                  ),
                                  _AnalysisKpiCard(
                                    width: cardWidth,
                                    icon:
                                        Icons
                                            .account_balance_wallet_outlined,
                                    label: 'Unpaid Balance',
                                    value: formatMoneyBig(
                                      amount:
                                          totals
                                              .unpaidBalance,
                                      context: context,
                                    ),
                                    sub:
                                        totals.unpaidBalance <=
                                                0.01
                                            ? 'All records settled'
                                            : 'Outstanding across active & past records',
                                    color:
                                        totals.unpaidBalance >
                                                0.01
                                            ? Colors
                                                .red
                                                .shade700
                                            : Colors
                                                .green
                                                .shade700,
                                  ),
                                  _AnalysisKpiCard(
                                    width: cardWidth,
                                    icon:
                                        Icons
                                            .design_services_rounded,
                                    label: 'Total Records',
                                    value:
                                        '${totals.totalRecords}',
                                    sub:
                                        '${totals.activeCount} active · ${totals.upcomingCount} scheduled · ${totals.endedCount} ended',
                                    color:
                                        Colors
                                            .indigo
                                            .shade600,
                                  ),
                                  _AnalysisKpiCard(
                                    width: cardWidth,
                                    icon:
                                        Icons
                                            .trending_up_rounded,
                                    label:
                                        'Avg. Record Value',
                                    value: formatMoneyMid(
                                      amount:
                                          totals
                                              .avgRecordValue,
                                      context: context,
                                    ),
                                    sub:
                                        'Average revenue per service record',
                                    color:
                                        Colors
                                            .teal
                                            .shade700,
                                  ),
                                  _AnalysisKpiCard(
                                    width: cardWidth,
                                    icon:
                                        Icons
                                            .cancel_outlined,
                                    label: 'Cancelled',
                                    value:
                                        '${totals.cancelledCount}',
                                    sub:
                                        'Excluded from revenue totals',
                                    color:
                                        Colors
                                            .orange
                                            .shade700,
                                  ),
                                ],
                              );
                            },
                          ),

                          // Top Performing Services Bar Chart
                          if (topServices.isNotEmpty)
                            _AnalysisCard(
                              title:
                                  'Top Services by Revenue',
                              icon: Icons.bar_chart_rounded,
                              child: SizedBox(
                                height: 220,
                                child: BarChart(
                                  BarChartData(
                                    alignment:
                                        BarChartAlignment
                                            .spaceAround,
                                    maxY: (topServices
                                                .first
                                                .revenue *
                                            1.2)
                                        .clamp(
                                          100,
                                          double.infinity,
                                        ),
                                    titlesData: FlTitlesData(
                                      topTitles:
                                          const AxisTitles(
                                            sideTitles:
                                                SideTitles(
                                                  showTitles:
                                                      false,
                                                ),
                                          ),
                                      rightTitles:
                                          const AxisTitles(
                                            sideTitles:
                                                SideTitles(
                                                  showTitles:
                                                      false,
                                                ),
                                          ),
                                      leftTitles:
                                          const AxisTitles(
                                            sideTitles:
                                                SideTitles(
                                                  showTitles:
                                                      false,
                                                ),
                                          ),
                                      bottomTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          getTitlesWidget: (
                                            val,
                                            meta,
                                          ) {
                                            final i =
                                                val.toInt();
                                            if (i < 0 ||
                                                i >=
                                                    topServices
                                                        .length) {
                                              return const SizedBox.shrink();
                                            }
                                            final name =
                                                topServices[i]
                                                    .label;
                                            return Padding(
                                              padding:
                                                  const EdgeInsets.only(
                                                    top: 6,
                                                  ),
                                              child: Text(
                                                name.length >
                                                        10
                                                    ? '${name.substring(0, 9)}…'
                                                    : name,
                                                style: const TextStyle(
                                                  fontSize:
                                                      10,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    borderData:
                                        FlBorderData(
                                          show: false,
                                        ),
                                    gridData: FlGridData(
                                      show: true,
                                      drawVerticalLine:
                                          false,
                                      getDrawingHorizontalLine:
                                          (_) => FlLine(
                                            color:
                                                Colors
                                                    .grey
                                                    .shade200,
                                            strokeWidth: 1,
                                          ),
                                    ),
                                    barGroups: [
                                      for (
                                        int i = 0;
                                        i <
                                            topServices
                                                .length;
                                        i++
                                      )
                                        BarChartGroupData(
                                          x: i,
                                          barRods: [
                                            BarChartRodData(
                                              toY:
                                                  topServices[i]
                                                      .revenue,
                                              color:
                                                  primary,
                                              width: 24,
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                    top:
                                                        Radius.circular(
                                                          6,
                                                        ),
                                                  ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          // Status Breakdown (tap to drill down)
                          _AnalysisCard(
                            title:
                                'Status Breakdown (Tap to View Table)',
                            icon:
                                Icons
                                    .pie_chart_outline_rounded,
                            child: Column(
                              spacing: 10,
                              children: [
                                _StatusBarRow(
                                  label: 'Active',
                                  count: totals.activeCount,
                                  total:
                                      totals.totalRecords,
                                  color:
                                      Colors.green.shade700,
                                  onTap:
                                      () => _openFilteredTable(
                                        ServiceRecordState
                                            .active,
                                      ),
                                ),
                                _StatusBarRow(
                                  label: 'Scheduled',
                                  count:
                                      totals.upcomingCount,
                                  total:
                                      totals.totalRecords,
                                  color:
                                      Colors.blue.shade700,
                                  onTap:
                                      () => _openFilteredTable(
                                        ServiceRecordState
                                            .upcoming,
                                      ),
                                ),
                                _StatusBarRow(
                                  label: 'Ended',
                                  count: totals.endedCount,
                                  total:
                                      totals.totalRecords,
                                  color:
                                      Colors.grey.shade700,
                                  onTap:
                                      () => _openFilteredTable(
                                        ServiceRecordState
                                            .ended,
                                      ),
                                ),
                                _StatusBarRow(
                                  label: 'Cancelled',
                                  count:
                                      totals.cancelledCount,
                                  total:
                                      totals.totalRecords,
                                  color:
                                      Colors.red.shade700,
                                  onTap:
                                      () => _openFilteredTable(
                                        ServiceRecordState
                                            .cancelled,
                                      ),
                                ),
                                _StatusBarRow(
                                  label: 'No-Show',
                                  count: totals.noShowCount,
                                  total:
                                      totals.totalRecords,
                                  color: serviceStateColor(
                                    ServiceRecordState
                                        .noShow,
                                  ),
                                  onTap:
                                      () => _openFilteredTable(
                                        ServiceRecordState
                                            .noShow,
                                      ),
                                ),
                              ],
                            ),
                          ),

                          // Distribution Breakdown (By Service / Category / Customer / Attendant / Creator)
                          _AnalysisCard(
                            title: 'Revenue Distribution',
                            icon:
                                Icons.leaderboard_outlined,
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              spacing: 12,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    for (final entry
                                        in const [
                                          (0, 'By Service'),
                                          (
                                            1,
                                            'By Category',
                                          ),
                                          (
                                            2,
                                            'By Customer',
                                          ),
                                          (
                                            3,
                                            'By Attendant',
                                          ),
                                          (4, 'Created By'),
                                        ])
                                      ChoiceChip(
                                        visualDensity:
                                            VisualDensity
                                                .compact,
                                        label: Text(
                                          entry.$2,
                                        ),
                                        selected:
                                            _distribTab ==
                                            entry.$1,
                                        onSelected:
                                            (_) => setState(
                                              () =>
                                                  _distribTab =
                                                      entry
                                                          .$1,
                                            ),
                                      ),
                                  ],
                                ),
                                if (distribBuckets.isEmpty)
                                  Text(
                                    'No service revenue in this period.',
                                    style: TextStyle(
                                      color:
                                          Colors
                                              .grey
                                              .shade600,
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b4
                                              .fontSize,
                                    ),
                                  )
                                else
                                  ...distribBuckets.take(10).map((
                                    b,
                                  ) {
                                    final share =
                                        totals.totalRevenue <=
                                                0
                                            ? 0.0
                                            : (b.revenue /
                                                    totals
                                                        .totalRevenue)
                                                .clamp(
                                                  0.0,
                                                  1.0,
                                                );
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment
                                              .start,
                                      spacing: 4,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${b.label} (${b.count})',
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow
                                                        .ellipsis,
                                                style: const TextStyle(
                                                  fontWeight:
                                                      FontWeight
                                                          .w600,
                                                  fontSize:
                                                      13,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '${formatMoneyMid(amount: b.revenue, context: context)} · ${(share * 100).toStringAsFixed(0)}%',
                                              style: TextStyle(
                                                fontWeight:
                                                    FontWeight
                                                        .bold,
                                                fontSize:
                                                    12,
                                                color:
                                                    primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(
                                                4,
                                              ),
                                          child: LinearProgressIndicator(
                                            value: share,
                                            minHeight: 7,
                                            backgroundColor:
                                                Colors
                                                    .grey
                                                    .shade200,
                                            valueColor:
                                                AlwaysStoppedAnimation(
                                                  primary,
                                                ),
                                          ),
                                        ),
                                      ],
                                    );
                                  }),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
    );
  }

  void _openFilteredTable(ServiceRecordState state) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) =>
                ServiceTableReportPage(initialState: state),
      ),
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _AnalysisCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: theme.lightModeColor.prColor300,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          child,
        ],
      ),
    );
  }
}

class _AnalysisKpiCard extends StatelessWidget {
  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _AnalysisKpiCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            sub,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBarRow extends StatelessWidget {
  final String label;
  final int count;
  final int total;
  final Color color;
  final VoidCallback onTap;

  const _StatusBarRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pct =
        total <= 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                Text(
                  '$count (${(pct * 100).toStringAsFixed(0)}%)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: color,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 7,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
