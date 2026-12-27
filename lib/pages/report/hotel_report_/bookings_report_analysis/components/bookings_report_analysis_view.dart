import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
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
import 'package:stockall/pages/report/hotel_report_/bookings_report_analysis/class/bookings_report_analysis_export_spec.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_analysis/class/bookings_report_analysis_logic.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/bookings_report_main_page.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/class/bookings_report_logic.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_analysis/class/rooms_report_analysis_logic.dart';
import 'package:stockall/providers/theme_provider.dart';

class BookingsReportAnalysisView extends StatefulWidget {
  final bool isDesktop;

  const BookingsReportAnalysisView({super.key, required this.isDesktop});

  @override
  State<BookingsReportAnalysisView> createState() =>
      _BookingsReportAnalysisViewState();
}

class _BookingsReportAnalysisViewState
    extends State<BookingsReportAnalysisView> {
  bool _loading = true;
  String? _error;
  RoomAnalysisPeriod _period = RoomAnalysisPeriod.thisMonth;
  DateTimeRange? _customRange;
  BusinessSession? _selectedSession;
  BookingPerformanceMetric _metric = BookingPerformanceMetric.totalAmount;
  int _distribTabIndex = 0; // 0: Room, 1: Customer, 2: Booking Type, 3: Staff

  List<BookingsReportRow> _rows = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load(refresh: true);
    });
  }

  Map<String, String> get _attendantNames => {
    for (final a in returnSubStaffProvider().subStaffsMain)
      if (a.uuid != null) a.uuid!: a.staffName ?? 'Sub Staff',
  };

  Map<String, String> get _departmentNames => {
    for (final d in returnDepartmentProvider().departments) d.uuid: d.name,
  };

  DateTimeRange? get _resolvedRange =>
      BookingsReportAnalysisBuilder.resolveDateRange(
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
      final roomsByUuid = {
        for (final r in roomsProvider.roomsMain) r.uuid: r,
      };
      _rows = BookingsReportBuilder.buildRows(
        bookings: bookingsProvider.bookings(),
        roomsByUuid: roomsByUuid,
        moneyOf: (b) => bookingsProvider.bookingMoneyFor(b, index: orderIdx),
        // New Order's records; service orders are extra services.
        ordersCountOf:
            (uuid) => bookingItemOrders(orderIdx[uuid] ?? const []).length,
        attendantNames: _attendantNames,
        departmentNames: _departmentNames,
        now: DateTime.now(),
        range: _selectedSession != null ? null : _resolvedRange,
      );
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  BookingsGroupBy get _distribGroupBy {
    switch (_distribTabIndex) {
      case 1:
        return BookingsGroupBy.customer;
      case 2:
        return BookingsGroupBy.bookingType;
      case 3:
        return BookingsGroupBy.staff;
      default:
        return BookingsGroupBy.room;
    }
  }

  String get _distributionLabel {
    switch (_distribTabIndex) {
      case 1:
        return 'by Customer';
      case 2:
        return 'by Booking Type';
      case 3:
        return 'by Staff';
      default:
        return 'by Room';
    }
  }

  ReportExportSpec _exportSpec() {
    final totals = BookingsReportBuilder.computeTotals(_rows);
    final statusBreakdown = BookingsReportAnalysisBuilder.summarizeBy(
      _rows,
      BookingsGroupBy.status,
      _metric,
    );
    final distribution = BookingsReportAnalysisBuilder.summarizeBy(
      _rows,
      _distribGroupBy,
      _metric,
    );
    return bookingsReportAnalysisExportSpec(
      totals: totals,
      statusBreakdown: statusBreakdown,
      distribution: distribution,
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

  List<BookingsReportRow> get _effectiveRows {
    if (_selectedSession == null) return _rows;
    return _rows
        .where(
          (r) => sessionMatchesRecord(
            session: _selectedSession!,
            recordSessionUuid: r.booking.sessionUuid,
            recordCreatedAt: r.booking.createdAt.toLocal(),
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final effective = _effectiveRows;
    final totals = BookingsReportBuilder.computeTotals(effective);
    final statusBreakdown = BookingsReportAnalysisBuilder.summarizeBy(
      effective,
      BookingsGroupBy.status,
      BookingPerformanceMetric.bookingCount,
    );
    final distribution = BookingsReportAnalysisBuilder.summarizeBy(
      effective,
      _distribGroupBy,
      _metric,
    );

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 252, 253, 255),
      appBar: appBar(
        context: context,
        title: 'Booking Summary',
        backAction: () => Navigator.of(context).pop(),
        widget: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded, size: 20),
              onPressed: _loading ? null : () => _load(refresh: true),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(child: Text('Error: $_error'))
              : SingleChildScrollView(
                padding: EdgeInsets.all(widget.isDesktop ? 24 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 18,
                  children: [
                    _toolbar(theme),
                    if (_rows.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: EmptyWidgetDisplayOnly(
                            title: 'No Bookings in Period',
                            subText:
                                'Select another period or All Time to view booking analysis.',
                            icon: Icons.event_note_outlined,
                            theme: theme,
                            height: 30,
                          ),
                        ),
                      )
                    else ...[
                      _kpiGrid(theme, totals),
                      _statusCard(theme, statusBreakdown),
                      _distributionCard(theme, distribution),
                    ],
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
            setState(() {
              _period = p;
              _selectedSession = null;
            });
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

  Widget _kpiGrid(ThemeProvider theme, BookingsReportTotals t) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final rate = BookingsReportAnalysisBuilder.collectionRate(t);
    final cards = [
      (
        'Total Bookings',
        '${t.count}',
        Icons.book_online_outlined,
        Colors.black87,
      ),
      (
        'Active',
        '${t.activeCount}',
        Icons.check_circle_outline,
        Colors.green.shade700,
      ),
      (
        'Checked Out',
        '${t.checkedOutCount}',
        Icons.logout_rounded,
        Colors.grey.shade700,
      ),
      (
        'Cancelled',
        '${t.cancelledCount}',
        Icons.cancel_outlined,
        Colors.red.shade600,
      ),
      (
        'Billed Hours',
        '${t.billedHours} hrs',
        Icons.access_time_rounded,
        Colors.black87,
      ),
      (
        'Room Revenue',
        money(t.roomAmount),
        Icons.hotel_outlined,
        Colors.black87,
      ),
      (
        'Orders Revenue',
        money(t.ordersAmount),
        Icons.receipt_long_outlined,
        Colors.black87,
      ),
      (
        'Total Revenue',
        money(t.totalAmount),
        Icons.payments_outlined,
        theme.lightModeColor.prColor300,
      ),
      (
        'Amount Paid',
        money(t.amountPaid),
        Icons.account_balance_wallet_outlined,
        Colors.green.shade700,
      ),
      (
        'Unpaid Balance',
        money(t.unpaidBalance),
        Icons.pending_actions_outlined,
        t.unpaidBalance > 0 ? Colors.red.shade600 : Colors.grey.shade700,
      ),
      (
        'Collection Rate',
        '${rate.toStringAsFixed(1)}%',
        Icons.percent_rounded,
        Colors.blue.shade700,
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

  Widget _statusCard(
    ThemeProvider theme,
    List<BookingAnalysisGroupSummary> breakdown,
  ) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final colors = [
      Colors.green.shade600,
      Colors.blue.shade600,
      Colors.orange.shade600,
      Colors.grey.shade600,
      Colors.red.shade600,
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
            'Booking Status Breakdown',
            style: TextStyle(
              fontSize: theme.mobileTexts.b1.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (breakdown.any((b) => b.count > 0))
            SizedBox(
              height: 160,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 36,
                  sections: [
                    for (var i = 0; i < breakdown.length; i++)
                      PieChartSectionData(
                        value: breakdown[i].count.toDouble(),
                        title: '${breakdown[i].count}',
                        radius: 46,
                        color: colors[i % colors.length],
                        titleStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          for (var i = 0; i < breakdown.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              mouseCursor: SystemMouseCursors.click,
              leading: CircleAvatar(
                radius: 7,
                backgroundColor: colors[i % colors.length],
              ),
              title: Text(
                '${breakdown[i].label} (${breakdown[i].count})',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Paid: ${money(breakdown[i].amountPaid)} · Balance: ${money(breakdown[i].unpaidBalance)}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
              trailing: Text(
                money(breakdown[i].totalAmount),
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
                        (_) => BookingsReportMainPage(
                          initialStatusName: breakdown[i].key,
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

  Widget _distributionCard(
    ThemeProvider theme,
    List<BookingAnalysisGroupSummary> groups,
  ) {
    String formatVal(BookingAnalysisGroupSummary g) {
      final v = BookingsReportAnalysisBuilder.groupMetricValue(g, _metric);
      return _metric.isMoney
          ? formatMoneyMid(amount: v, context: context)
          : '${v.toInt()}';
    }

    String money(double v) => formatMoneyMid(amount: v, context: context);
    final tabs = [
      (0, 'Room'),
      (1, 'Customer'),
      (2, 'Booking Type'),
      (3, 'Staff'),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  'Performance Breakdown',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b1.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              DropdownButton<BookingPerformanceMetric>(
                value: _metric,
                underline: const SizedBox(),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
                items: [
                  for (final m in BookingPerformanceMetric.values)
                    DropdownMenuItem(value: m, child: Text(m.label)),
                ],
                onChanged: (m) {
                  if (m != null) setState(() => _metric = m);
                },
              ),
            ],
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
          for (final g in groups.take(15))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              mouseCursor: SystemMouseCursors.click,
              title: Text(
                '${g.label} (${g.count})',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${g.billedHours} hrs · Paid: ${money(g.amountPaid)} · Balance: ${money(g.unpaidBalance)}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
              trailing: Text(
                formatVal(g),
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
                        (_) => BookingsReportMainPage(
                          initialRoomUuid:
                              _distribTabIndex == 0 ? g.key : null,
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
