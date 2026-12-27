import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/pages/report/components/session_filter_button.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/export/report_export_button.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/components/report_pill.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_analysis/class/rooms_report_analysis_export_spec.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_analysis/class/rooms_report_analysis_logic.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_logic.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/rooms_report_main_page.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

class RoomsReportAnalysisView extends StatefulWidget {
  final bool isDesktop;

  const RoomsReportAnalysisView({super.key, required this.isDesktop});

  @override
  State<RoomsReportAnalysisView> createState() =>
      _RoomsReportAnalysisViewState();
}

class _RoomsReportAnalysisViewState extends State<RoomsReportAnalysisView> {
  bool _loading = true;
  String? _error;
  RoomAnalysisPeriod _period = RoomAnalysisPeriod.thisMonth;
  DateTimeRange? _customRange;
  BusinessSession? _selectedSession;
  RoomPerformanceMetric _metric = RoomPerformanceMetric.totalRevenue;
  int _distribTabIndex = 0; // 0: Category, 1: Status, 2: Attendant, 3: Dept

  List<RoomsReportRow> _rows = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load(refresh: true);
    });
  }

  bool get _departmentsEnabled =>
      returnShopProvider().userShop()?.manageDepartments == true;

  Map<String, String> get _categoryNames => {
    for (final c in returnRoomCategoriesProvider().categoriesMain)
      c.uuid: c.name,
  };

  Map<String, String> get _departmentNames => {
    for (final d in returnDepartmentProvider().departments) d.uuid: d.name,
  };

  Map<String, String> get _attendantNames => {
    for (final a in returnSubStaffProvider().subStaffsMain)
      if (a.uuid != null) a.uuid!: a.staffName ?? 'Sub Staff',
  };

  DateTimeRange? get _resolvedRange =>
      RoomsReportAnalysisBuilder.resolveDateRange(
        period: _period,
        now: resolveBusinessDate(DateTime.now()),
        customRange: _customRange,
      );

  String get _rangeLabel {
    if (_period == RoomAnalysisPeriod.allTime) return 'All Time';
    final r = _resolvedRange;
    if (r == null) return _period.label;
    if (formatDateTime(r.start) == formatDateTime(r.end)) {
      return formatDateTime(r.start);
    }
    return '${formatDateTime(r.start)} - ${formatDateTime(r.end)}';
  }

  Future<void> _load({required bool refresh}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (refresh && mounted) {
        await RefreshFunctions(context).getHotelData();
      }
      if (!mounted) return;
      final roomsProvider = returnRoomsProvider();
      final bookingsProvider = returnBookingRecordsProvider();
      final orderIdx = bookingsProvider.bookingOrdersIndex();
      final allBookings = bookingsProvider.bookings();
      final bookings =
          _selectedSession == null
              ? allBookings
              : allBookings
                  .where(
                    (b) => sessionMatchesRecord(
                      session: _selectedSession!,
                      recordSessionUuid: b.sessionUuid,
                      recordCreatedAt: b.createdAt.toLocal(),
                    ),
                  )
                  .toList();
      _rows = RoomsReportBuilder.buildRows(
        rooms: roomsProvider.rooms(),
        bookings: bookings,
        statusOf: roomsProvider.statusOf,
        moneyOf: (b) => bookingsProvider.bookingMoneyFor(b, index: orderIdx),
        categoryNames: _categoryNames,
        departmentNames: _departmentNames,
        attendantNames: _attendantNames,
        range: _selectedSession != null ? null : _resolvedRange,
      );
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  List<RoomAnalysisGroupSummary> _distributionList() {
    if (_distribTabIndex == 1) {
      return RoomsReportAnalysisBuilder.summarizeByStatus(_rows);
    }
    final groupBy =
        _distribTabIndex == 0
            ? RoomsGroupBy.category
            : _distribTabIndex == 2
            ? RoomsGroupBy.attendant
            : RoomsGroupBy.department;
    final groups = RoomsReportBuilder.groupRows(
      rows: _rows,
      groupBy: groupBy,
      categoryNames: _categoryNames,
      departmentNames: _departmentNames,
      attendantNames: _attendantNames,
    );
    return RoomsReportAnalysisBuilder.summarizeGroups(groups);
  }

  String get _distributionLabel {
    switch (_distribTabIndex) {
      case 1:
        return 'by Status';
      case 2:
        return 'by Attendant';
      case 3:
        return 'by Department';
      default:
        return 'by Category';
    }
  }

  ReportExportSpec _exportSpec() {
    final totals = RoomsReportBuilder.computeTotals(_rows);
    final top = RoomsReportAnalysisBuilder.topRooms(_rows, _metric);
    return roomsReportAnalysisExportSpec(
      totals: totals,
      topRooms: top,
      distribution: _distributionList(),
      distributionLabel: _distributionLabel,
      rangeLabel: _rangeLabel,
      range: _resolvedRange,
    );
  }

  void _pickCustomRange(ThemeProvider theme) {
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        setState(() {
          _period = RoomAnalysisPeriod.custom;
          _customRange = DateTimeRange(start: date, end: date);
        });
        _load(refresh: false);
      },
      rangeDate: (start, end) {
        if (start == null || end == null || !mounted) return;
        setState(() {
          _period = RoomAnalysisPeriod.custom;
          _customRange = DateTimeRange(start: start, end: end);
        });
        _load(refresh: false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final totals = RoomsReportBuilder.computeTotals(_rows);
    final top = RoomsReportAnalysisBuilder.topRooms(_rows, _metric);
    final distribution = _distributionList();

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 252, 253, 255),
      appBar: appBar(
        context: context,
        title: 'Rooms Report Analysis',
        backAction: () => Navigator.of(context).pop(),
        widget: Padding(
          padding: const EdgeInsets.only(right: 10.0),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(10),
              onTap: _loading ? null : () => _load(refresh: true),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    Text(
                      'Refresh',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Icon(Icons.refresh_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(child: Text('Error: $_error'))
              : _rows.isEmpty
              ? Center(
                child: EmptyWidgetDisplayOnly(
                  title: 'No Rooms Yet',
                  subText: 'Add rooms to view rooms analysis.',
                  icon: Icons.hotel_outlined,
                  theme: theme,
                  height: 30,
                ),
              )
              : SingleChildScrollView(
                padding: EdgeInsets.all(widget.isDesktop ? 24 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 18,
                  children: [
                    _toolbar(theme),
                    _kpiGrid(theme, totals),
                    _topRoomsCard(theme, top),
                    _distributionCard(theme, distribution),
                  ],
                ),
              ),
    );
  }

  Widget _toolbar(ThemeProvider theme) {
    final accent = theme.lightModeColor.prColor300;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PopupMenuButton<RoomAnalysisPeriod>(
          tooltip: 'Select Period',
          offset: const Offset(0, 42),
          color: Colors.white,
          onSelected: (p) {
            if (p == RoomAnalysisPeriod.custom) {
              _pickCustomRange(theme);
              return;
            }
            setState(() => _period = p);
            _load(refresh: false);
          },
          itemBuilder:
              (_) => [
                for (final p in RoomAnalysisPeriod.values)
                  PopupMenuItem(
                    value: p,
                    height: 38,
                    child: Row(
                      spacing: 8,
                      children: [
                        Icon(
                          _period == p ? Icons.check_rounded : null,
                          size: 16,
                          color: accent,
                        ),
                        Text(
                          p.label,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            fontWeight: _period == p ? FontWeight.bold : null,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
          child: ReportPill(
            theme: theme,
            icon: Icons.date_range_outlined,
            label: _rangeLabel,
            highlighted: true,
          ),
        ),
        SessionFilterButton(
          selectedSession: _selectedSession,
          initialDate: _customRange?.start,
          onChanged: (s) {
            setState(() => _selectedSession = s);
            _load(refresh: false);
          },
        ),
        ReportExportButton(
          showRollWidthEntries: false,
          buildSpec: _exportSpec,
        ),
      ],
    );
  }

  Widget _kpiGrid(ThemeProvider theme, RoomsReportTotals t) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final cards = [
      ('Total Rooms', '${t.roomCount}', Icons.hotel_outlined, Colors.black87),
      (
        'Available Now',
        '${t.availableCount}',
        Icons.check_circle_outline,
        Colors.green.shade700,
      ),
      (
        'Booked Now',
        '${t.bookedCount}',
        Icons.event_busy_outlined,
        Colors.orange.shade700,
      ),
      (
        'Unavailable',
        '${t.unavailableCount}',
        Icons.block_outlined,
        Colors.red.shade600,
      ),
      (
        'Bookings',
        '${t.totalBookings}',
        Icons.book_online_outlined,
        Colors.black87,
      ),
      (
        'Billed Hours',
        '${t.billedHours} hrs',
        Icons.access_time_rounded,
        Colors.black87,
      ),
      (
        'Total Revenue',
        money(t.totalRevenue),
        Icons.payments_outlined,
        theme.lightModeColor.prColor300,
      ),
      (
        'Amount Paid',
        money(t.totalPaid),
        Icons.account_balance_wallet_outlined,
        Colors.green.shade700,
      ),
      (
        'Unpaid Balance',
        money(t.unpaidBalance),
        Icons.pending_actions_outlined,
        t.unpaidBalance > 0 ? Colors.red.shade600 : Colors.grey.shade700,
      ),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final (label, val, icon, color) in cards)
          Container(
            width: widget.isDesktop ? 195 : 162,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: const [
                BoxShadow(color: Color(0x0D000000), blurRadius: 6),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    Icon(icon, size: 16, color: color),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  val,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.h4.fontSize,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _topRoomsCard(ThemeProvider theme, List<RoomsReportRow> top) {
    String formatVal(RoomsReportRow r) {
      final v = RoomsReportAnalysisBuilder.metricValue(r, _metric);
      return _metric.isMoney
          ? formatMoneyMid(amount: v, context: context)
          : '${v.toInt()}';
    }

    final maxVal =
        top.isEmpty
            ? 1.0
            : top
                .map((r) => RoomsReportAnalysisBuilder.metricValue(r, _metric))
                .reduce((a, b) => a > b ? a : b)
                .clamp(1.0, double.infinity);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 6)],
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Top Performing Rooms',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b1.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              DropdownButton<RoomPerformanceMetric>(
                value: _metric,
                underline: const SizedBox(),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
                items: [
                  for (final m in RoomPerformanceMetric.values)
                    DropdownMenuItem(value: m, child: Text(m.label)),
                ],
                onChanged: (m) {
                  if (m != null) setState(() => _metric = m);
                },
              ),
            ],
          ),
          if (top.isNotEmpty)
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  maxY: maxVal * 1.15,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= top.length) {
                            return const SizedBox();
                          }
                          final name = top[idx].room.name;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              name.length > 8
                                  ? '${name.substring(0, 7)}…'
                                  : name,
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < top.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: RoomsReportAnalysisBuilder.metricValue(
                              top[i],
                              _metric,
                            ),
                            color: theme.lightModeColor.prColor300,
                            width: 18,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          for (var i = 0; i < top.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              mouseCursor: SystemMouseCursors.click,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: theme.lightModeColor.prColor300.withAlpha(30),
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: theme.lightModeColor.prColor300,
                  ),
                ),
              ),
              title: Text(
                top[i].room.name,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${top[i].statusLabel} · ${top[i].totalBookings} bookings · ${top[i].categoryNames}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
              trailing: Text(
                formatVal(top[i]),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RoomDetailsPage(roomUuid: top[i].room.uuid),
                  ),
                );
              },
            ),
        ],
        ),
      ),
    );
  }

  Widget _distributionCard(
    ThemeProvider theme,
    List<RoomAnalysisGroupSummary> groups,
  ) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final tabs = [
      (0, 'Category'),
      (1, 'Status'),
      (2, 'Attendant'),
      if (_departmentsEnabled) (3, 'Department'),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 6)],
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(
            'Distribution Breakdown',
            style: TextStyle(
              fontSize: theme.mobileTexts.b1.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final (idx, title) in tabs)
                ChoiceChip(
                  label: Text(title),
                  selected: _distribTabIndex == idx,
                  onSelected: (_) => setState(() => _distribTabIndex = idx),
                ),
            ],
          ),
          for (final g in groups)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              mouseCursor: SystemMouseCursors.click,
              title: Text(
                '${g.label} (${g.roomCount} rooms)',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${g.bookingsCount} bookings · ${g.billedHours} hrs · Paid: ${money(g.totalPaid)}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
              trailing: Text(
                money(g.totalRevenue),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (_) => RoomsReportMainPage(
                          initialCategoryKey:
                              _distribTabIndex == 0 ? g.key : null,
                          initialStatusName:
                              _distribTabIndex == 1 ? g.key : null,
                        ),
                  ),
                );
              },
            ),
        ],
        ),
      ),
    );
  }
}
