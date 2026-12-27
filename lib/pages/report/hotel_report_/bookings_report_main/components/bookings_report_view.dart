import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/pages/report/components/session_filter_button.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/report/components/export/report_export_button.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/components/report_pager.dart';
import 'package:stockall/pages/report/components/report_pill.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/class/bookings_report_export_spec.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/class/bookings_report_logic.dart';
import 'package:stockall/providers/theme_provider.dart';

class _Col {
  final String label;
  final double width;
  final BookingsSortField? sort;
  final TextAlign align;
  final Widget Function(BookingsReportRow row, int index) cell;
  final String Function(BookingsReportTotals t)? totalText;

  const _Col({
    required this.label,
    required this.width,
    required this.cell,
    this.sort,
    this.align = TextAlign.center,
    this.totalText,
  });
}

class BookingsReportView extends StatefulWidget {
  final bool isDesktop;
  final String? initialRoomUuid;
  final String? initialStatusName;

  const BookingsReportView({
    super.key,
    required this.isDesktop,
    this.initialRoomUuid,
    this.initialStatusName,
  });

  @override
  State<BookingsReportView> createState() => _BookingsReportViewState();
}

class _BookingsReportViewState extends State<BookingsReportView> {
  static const int _pageSize = 50;

  final BookingsReportFilters _filters = BookingsReportFilters();
  final _searchCtrl = TextEditingController();
  final _minTotalCtrl = TextEditingController();
  final _maxTotalCtrl = TextEditingController();
  final _hScroll = ScrollController();
  final _vScroll = ScrollController();

  BookingsSortField _sortField = BookingsSortField.createdAt;
  bool _ascending = false;
  BookingsGroupBy _groupBy = BookingsGroupBy.off;
  int _page = 1;
  bool _showFilters = false;
  bool _isAllTime = true;
  DateTimeRange? _range;
  BusinessSession? _selectedSession;
  bool _loading = true;
  String? _error;

  List<BookingsReportRow> _baseRows = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialRoomUuid != null) {
      _filters.roomUuid = widget.initialRoomUuid;
    }
    if (widget.initialStatusName != null) {
      for (final s in BookingsReportStatusFilter.values) {
        if (s.name == widget.initialStatusName) _filters.status = s;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load(refresh: true);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _minTotalCtrl.dispose();
    _maxTotalCtrl.dispose();
    _hScroll.dispose();
    _vScroll.dispose();
    super.dispose();
  }

  bool get _departmentsEnabled =>
      returnShopProvider().userShop()?.manageDepartments == true;

  Map<String, String> get _roomNames => {
    for (final r in returnRoomsProvider().rooms()) r.uuid: r.name,
  };

  Map<String, String> get _attendantNames => {
    for (final a in returnSubStaffProvider().subStaffsMain)
      if (a.uuid != null) a.uuid!: a.staffName ?? 'Sub Staff',
  };

  Map<String, String> get _departmentNames => {
    for (final d in returnDepartmentProvider().departments) d.uuid: d.name,
  };

  String get _rangeLabel {
    if (_isAllTime || _range == null) return 'All Time';
    if (formatDateTime(_range!.start) == formatDateTime(_range!.end)) {
      return formatDateTime(_range!.start);
    }
    return '${formatDateTime(_range!.start)} - ${formatDateTime(_range!.end)}';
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
      _baseRows = BookingsReportBuilder.buildRows(
        bookings: bookingsProvider.bookings(),
        roomsByUuid: roomsByUuid,
        moneyOf: (b) => bookingsProvider.bookingMoneyFor(b, index: orderIdx),
        // New Order's records; service orders are extra services.
        ordersCountOf:
            (uuid) => bookingItemOrders(orderIdx[uuid] ?? const []).length,
        attendantNames: _attendantNames,
        departmentNames: _departmentNames,
        now: DateTime.now(),
        range: _isAllTime ? null : _range,
      );
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  List<BookingsReportRow> get _filteredRows {
    final sessionRows = _selectedSession == null
        ? _baseRows
        : _baseRows
            .where(
              (r) => sessionMatchesRecord(
                session: _selectedSession!,
                recordSessionUuid: r.booking.sessionUuid,
                recordCreatedAt: r.booking.createdAt,
              ),
            )
            .toList();
    return BookingsReportBuilder.applyFiltersAndSort(
      rows: sessionRows,
      filters: _filters,
      sortField: _sortField,
      ascending: _ascending,
    );
  }

  ReportExportSpec _exportSpec(List<BookingsReportRow> rows) {
    return bookingsReportExportSpec(
      rows: rows,
      filters: _filters,
      sortField: _sortField,
      ascending: _ascending,
      groupBy: _groupBy,
      rangeLabel: _rangeLabel,
      range: _isAllTime ? null : _range,
      roomNames: _roomNames,
      attendantNames: _attendantNames,
    );
  }

  void _pickDateRange(ThemeProvider theme) {
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        setState(() {
          _isAllTime = false;
          _range = DateTimeRange(start: date, end: date);
          _selectedSession = null;
          _page = 1;
        });
        _load(refresh: false);
      },
      rangeDate: (start, end) {
        if (start == null || end == null || !mounted) return;
        setState(() {
          _isAllTime = false;
          _range = DateTimeRange(start: start, end: end);
          _selectedSession = null;
          _page = 1;
        });
        _load(refresh: false);
      },
    );
  }

  void _toggleSort(BookingsSortField field) {
    setState(() {
      if (_sortField == field) {
        _ascending = !_ascending;
      } else {
        _sortField = field;
        _ascending =
            field == BookingsSortField.roomName ||
            field == BookingsSortField.customerName ||
            field == BookingsSortField.status;
      }
      _page = 1;
    });
  }

  void _resetAll() {
    _searchCtrl.clear();
    _minTotalCtrl.clear();
    _maxTotalCtrl.clear();
    setState(() {
      _filters.reset();
      _isAllTime = true;
      _range = null;
      _selectedSession = null;
      _page = 1;
    });
    _load(refresh: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final rows = _filteredRows;
    final totals = BookingsReportBuilder.computeTotals(rows);
    final groups =
        _groupBy == BookingsGroupBy.off
            ? const <BookingsReportGroup>[]
            : BookingsReportBuilder.groupRows(rows: rows, groupBy: _groupBy);
    final bounds = reportPageBounds(rows.length, _page, pageSize: _pageSize);

    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Bookings Report',
        backAction: () => Navigator.of(context).pop(),
        widget: Padding(
          padding: const EdgeInsets.only(right: 10),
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
      body: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: widget.isDesktop ? 20 : 12,
        ),
        child: Column(
          children: [
            const SizedBox(height: 8),
            _toolbar(theme, rows),
            if (_showFilters) _filterPanel(theme),
            _activeChips(theme),
            Expanded(child: _content(theme, rows, totals, groups, bounds)),
            if (!_loading && _groupBy == BookingsGroupBy.off && rows.isNotEmpty)
              ReportPager(
                theme: theme,
                page: bounds.page,
                totalPages: bounds.pages,
                totalCount: rows.length,
                firstIndex: bounds.start + 1,
                lastIndex: bounds.end,
                itemLabel: 'bookings',
                onPage: (p) => setState(() => _page = p),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _toolbar(ThemeProvider theme, List<BookingsReportRow> rows) {
    final accent = theme.lightModeColor.prColor300;
    final activeCount =
        (_filters.status != null ? 1 : 0) +
        (_filters.bookingType != null ? 1 : 0) +
        (_filters.paymentStatus != null ? 1 : 0) +
        (_filters.roomUuid != null ? 1 : 0) +
        (_filters.attendantUuid != null ? 1 : 0) +
        (_filters.departmentUuid != null ? 1 : 0) +
        (_filters.minTotal != null || _filters.maxTotal != null ? 1 : 0);

    return Wrap(
      spacing: 2,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: widget.isDesktop ? 260 : double.infinity,
          height: 38,
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) {
              setState(() {
                _filters.search = v;
                _page = 1;
              });
            },
            style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 9,
              ),
              hintText: 'Search room, customer, ref, staff...',
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon:
                  _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {
                            _filters.search = '';
                            _page = 1;
                          });
                        },
                      ),
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(5),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        ReportPill(
          theme: theme,
          icon: Icons.date_range_outlined,
          label: _rangeLabel,
          highlighted: !_isAllTime,
          onTap: () => _pickDateRange(theme),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 6.0),
          child: SessionFilterButton(
            selectedSession: _selectedSession,
            initialDate: _range?.start,
            onChanged: (s) {
              final needReload = s != null && !_isAllTime;
              setState(() {
                _selectedSession = s;
                if (s != null) {
                  _isAllTime = true;
                  _range = null;
                }
                _page = 1;
              });
              if (needReload) {
                _load(refresh: false);
              }
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 6.0, right: 5),
          child: ReportPill(
            theme: theme,
            icon: Icons.tune_rounded,
            label: activeCount == 0 ? 'Filters' : 'Filters ($activeCount)',
            highlighted: _showFilters || activeCount > 0,
            onTap: () => setState(() => _showFilters = !_showFilters),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 5),
          child: PopupMenuButton<BookingsGroupBy>(
            tooltip: 'Group rows',
            offset: const Offset(0, 42),
            color: Colors.white,
            onSelected: (g) {
              if (g != _groupBy) {
                setState(() {
                  _groupBy = g;
                  _page = 1;
                });
              }
            },
            itemBuilder:
                (_) => [
                  for (final g in BookingsGroupBy.values)
                    PopupMenuItem(
                      value: g,
                      height: 38,
                      child: Row(
                        spacing: 8,
                        children: [
                          Icon(
                            _groupBy == g ? Icons.check_rounded : null,
                            size: 16,
                            color: accent,
                          ),
                          Text(
                            g.label,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              fontWeight:
                                  _groupBy == g ? FontWeight.bold : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
            child: ReportPill(
              theme: theme,
              icon: Icons.workspaces_outline,
              label:
                  _groupBy == BookingsGroupBy.off
                      ? 'Group by'
                      : 'Group: ${_groupBy.label}',
              highlighted: _groupBy != BookingsGroupBy.off,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 5, right: 5),
          child: ReportExportButton(
            showRollWidthEntries: false,
            buildSpec: () => _exportSpec(rows),
          ),
        ),
        if (_filters.hasActiveFilters || !_isAllTime)
          ReportPill(
            theme: theme,
            icon: Icons.filter_alt_off,
            label: 'Reset All Filters',
            onTap: _resetAll,
            color: accent,
          ),
      ],
    );
  }

  Widget _filterPanel(ThemeProvider theme) {
    final rooms = returnRoomsProvider().rooms();
    final attendants = returnSubStaffProvider().roomAttendantSubStaffs();
    final departments = returnDepartmentProvider().departments;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 5)],
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _dropdownFilter<BookingsReportStatusFilter?>(
            theme,
            label: 'Status',
            value: _filters.status,
            items: [
              const DropdownMenuItem(value: null, child: Text('All Statuses')),
              for (final s in BookingsReportStatusFilter.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged:
                (v) => setState(() {
                  _filters.status = v;
                  _page = 1;
                }),
          ),
          _dropdownFilter<int?>(
            theme,
            label: 'Type',
            value: _filters.bookingType,
            items: const [
              DropdownMenuItem(value: null, child: Text('All Types')),
              DropdownMenuItem(
                value: BookingType.shortTime,
                child: Text('Short-time'),
              ),
              DropdownMenuItem(
                value: BookingType.fullTime,
                child: Text('Full-time'),
              ),
            ],
            onChanged:
                (v) => setState(() {
                  _filters.bookingType = v;
                  _page = 1;
                }),
          ),
          _dropdownFilter<BookingsPaymentStatusFilter?>(
            theme,
            label: 'Payment',
            value: _filters.paymentStatus,
            items: [
              const DropdownMenuItem(value: null, child: Text('All Payments')),
              for (final p in BookingsPaymentStatusFilter.values)
                DropdownMenuItem(value: p, child: Text(p.label)),
            ],
            onChanged:
                (v) => setState(() {
                  _filters.paymentStatus = v;
                  _page = 1;
                }),
          ),
          _dropdownFilter<String?>(
            theme,
            label: 'Room',
            value: _filters.roomUuid,
            items: [
              const DropdownMenuItem(value: null, child: Text('All Rooms')),
              for (final r in rooms)
                DropdownMenuItem(value: r.uuid, child: Text(r.name)),
            ],
            onChanged:
                (v) => setState(() {
                  _filters.roomUuid = v;
                  _page = 1;
                }),
          ),
          _dropdownFilter<String?>(
            theme,
            label: 'Attendant',
            value: _filters.attendantUuid,
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('All Attendants'),
              ),
              const DropdownMenuItem(
                value: '__none__',
                child: Text('Unassigned'),
              ),
              for (final a in attendants)
                if (a.uuid != null)
                  DropdownMenuItem(
                    value: a.uuid,
                    child: Text(a.staffName ?? 'Sub Staff'),
                  ),
            ],
            onChanged:
                (v) => setState(() {
                  _filters.attendantUuid = v;
                  _page = 1;
                }),
          ),
          if (_departmentsEnabled)
            _dropdownFilter<String?>(
              theme,
              label: 'Department',
              value: _filters.departmentUuid,
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('All Departments'),
                ),
                const DropdownMenuItem(
                  value: '__none__',
                  child: Text('Unassigned'),
                ),
                for (final d in departments)
                  DropdownMenuItem(value: d.uuid, child: Text(d.name)),
              ],
              onChanged:
                  (v) => setState(() {
                    _filters.departmentUuid = v;
                    _page = 1;
                  }),
            ),
          SizedBox(
            width: 130,
            child: TextField(
              controller: _minTotalCtrl,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                setState(() {
                  _filters.minTotal = double.tryParse(v.trim());
                  _page = 1;
                });
              },
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Min Total',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 130,
            child: TextField(
              controller: _maxTotalCtrl,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                setState(() {
                  _filters.maxTotal = double.tryParse(v.trim());
                  _page = 1;
                });
              },
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Max Total',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeChips(ThemeProvider theme) {
    final chips = <Widget>[];
    void addChip(String label, VoidCallback onDeleted) {
      chips.add(
        Chip(
          label: Text(
            label,
            style: TextStyle(fontSize: theme.mobileTexts.b4.fontSize),
          ),
          onDeleted: onDeleted,
          visualDensity: VisualDensity.compact,
          backgroundColor: Colors.grey.shade100,
        ),
      );
    }

    if (_filters.status != null) {
      addChip(
        'Status: ${_filters.status!.label}',
        () => setState(() {
          _filters.status = null;
          _page = 1;
        }),
      );
    }
    if (_filters.paymentStatus != null) {
      addChip(
        'Payment: ${_filters.paymentStatus!.label}',
        () => setState(() {
          _filters.paymentStatus = null;
          _page = 1;
        }),
      );
    }
    if (_filters.roomUuid != null) {
      addChip(
        'Room: ${_roomNames[_filters.roomUuid] ?? ''}',
        () => setState(() {
          _filters.roomUuid = null;
          _page = 1;
        }),
      );
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(spacing: 6, runSpacing: 4, children: chips),
      ),
    );
  }

  Widget _content(
    ThemeProvider theme,
    List<BookingsReportRow> rows,
    BookingsReportTotals totals,
    List<BookingsReportGroup> groups,
    ({int page, int pages, int start, int end}) bounds,
  ) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text('Error: $_error'));
    }
    if (rows.isEmpty) {
      return Center(
        child: EmptyWidgetDisplayOnly(
          title: 'No Bookings Found',
          subText: 'No bookings match the selected filters.',
          icon: Icons.event_note_outlined,
          theme: theme,
          height: 30,
        ),
      );
    }
    if (_groupBy != BookingsGroupBy.off) {
      return _groupedList(theme, groups);
    }
    final pageRows = rows.sublist(bounds.start, bounds.end);
    return _table(theme, pageRows, totals);
  }

  List<_Col> _columns(ThemeProvider theme) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    return [
      _Col(
        label: 'Ref',
        width: 90,
        align: TextAlign.left,
        cell:
            (r, _) => Text(
              '#${r.ref}',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
        totalText: (t) => 'TOTAL (${t.count})',
      ),
      _Col(
        label: 'Room',
        width: 140,
        sort: BookingsSortField.roomName,
        align: TextAlign.left,
        cell:
            (r, _) => Text(
              r.booking.roomName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
      ),
      _Col(
        label: 'Customer',
        width: 170,
        sort: BookingsSortField.customerName,
        align: TextAlign.left,
        cell: (r, _) {
          final meta = <String>[
            if ((r.customerPhone ?? '').isNotEmpty) r.customerPhone!,
            if ((r.customerIdNumber ?? '').isNotEmpty)
              'ID: ${r.customerIdNumber}',
            if ((r.customerAdditionalInfo ?? '').isNotEmpty)
              r.customerAdditionalInfo!,
          ];
          if (meta.isEmpty) {
            return Text(
              r.customerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            );
          }
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.customerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              ),
              Text(
                meta.join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b5.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          );
        },
      ),
      _Col(
        label: 'Status',
        width: 110,
        sort: BookingsSortField.status,
        cell:
            (r, _) => Text(
              r.statusLabel,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.w600,
                color:
                    r.status == BookingsReportStatusFilter.active
                        ? Colors.green.shade700
                        : r.status == BookingsReportStatusFilter.cancelled
                        ? Colors.red.shade600
                        : r.status == BookingsReportStatusFilter.overdue
                        ? Colors.orange.shade700
                        : Colors.grey.shade700,
              ),
            ),
      ),
      _Col(
        label: 'Type',
        width: 100,
        cell:
            (r, _) => Text(
              r.bookingTypeLabel,
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
      ),
      _Col(
        label: 'Created',
        width: 150,
        sort: BookingsSortField.createdAt,
        cell:
            (r, _) => Text(
              formatDateWithTime(r.booking.createdAt),
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
      ),
      _Col(
        label: 'Check-In',
        width: 150,
        sort: BookingsSortField.start,
        cell: (r, _) {
          final at = r.checkedInAt;
          return Text(
            at != null ? formatDateWithTime(at) : 'Nil',
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              color: at == null ? Colors.grey.shade600 : null,
            ),
          );
        },
      ),
      _Col(
        label: 'Check-Out',
        width: 150,
        sort: BookingsSortField.end,
        cell: (r, _) {
          final at = r.checkedOutAt;
          return Text(
            at != null ? formatDateWithTime(at) : 'Nil',
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              color: at == null ? Colors.grey.shade600 : null,
            ),
          );
        },
      ),
      _Col(
        label: 'Hours',
        width: 80,
        sort: BookingsSortField.billedHours,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              '${r.booking.billedHours}',
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => '${t.billedHours}',
      ),
      _Col(
        label: 'Room Amt',
        width: 120,
        sort: BookingsSortField.roomAmount,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.roomAmount),
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => money(t.roomAmount),
      ),
      _Col(
        label: 'Orders',
        width: 110,
        sort: BookingsSortField.ordersAmount,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.ordersAmount),
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => money(t.ordersAmount),
      ),
      _Col(
        label: 'Total',
        width: 125,
        sort: BookingsSortField.totalAmount,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.totalAmount),
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
        totalText: (t) => money(t.totalAmount),
      ),
      _Col(
        label: 'Paid',
        width: 120,
        sort: BookingsSortField.amountPaid,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.amountPaid),
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => money(t.amountPaid),
      ),
      _Col(
        label: 'Balance',
        width: 120,
        sort: BookingsSortField.balance,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.unpaidBalance),
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: r.unpaidBalance > 0 ? Colors.red.shade600 : null,
              ),
            ),
        totalText: (t) => money(t.unpaidBalance),
      ),
      _Col(
        label: 'Payment',
        width: 100,
        cell:
            (r, _) => Text(
              r.paymentStatusLabel,
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
      ),
      _Col(
        label: 'Staff',
        width: 120,
        cell:
            (r, _) => Text(
              r.staffName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
      ),
    ];
  }

  Widget _table(
    ThemeProvider theme,
    List<BookingsReportRow> rows,
    BookingsReportTotals totals,
  ) {
    final cols = _columns(theme);
    final totalWidth = cols.fold<double>(0, (s, c) => s + c.width);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12)],
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w =
                totalWidth > constraints.maxWidth
                    ? totalWidth
                    : constraints.maxWidth;
            return Scrollbar(
              controller: _vScroll,
              thumbVisibility: true,
              notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
              child: Scrollbar(
                controller: _hScroll,
                thumbVisibility: true,
                notificationPredicate: (n) => n.metrics.axis == Axis.horizontal,
                child: SingleChildScrollView(
                  controller: _hScroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: w,
                    height: constraints.maxHeight,
                    child: Column(
                      children: [
                        Container(
                          height: 48,
                          color: theme.lightModeColor.prColor300.withAlpha(22),
                          child: Row(
                            children: [
                              for (final c in cols) _headerCell(theme, c),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(
                              context,
                            ).copyWith(scrollbars: false),
                            child: ListView.builder(
                              controller: _vScroll,
                              itemCount: rows.length,
                              itemExtent: 52,
                              itemBuilder:
                                  (context, i) =>
                                      _rowWidget(theme, cols, rows[i], i),
                            ),
                          ),
                        ),
                        const Divider(height: 1, thickness: 1),
                        _totalsRow(theme, cols, totals),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _headerCell(ThemeProvider theme, _Col c) {
    final active = c.sort != null && _sortField == c.sort;
    return SizedBox(
      width: c.width,
      height: 48,
      child: InkWell(
        onTap: c.sort == null ? null : () => _toggleSort(c.sort!),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment:
                c.align == TextAlign.right
                    ? MainAxisAlignment.end
                    : c.align == TextAlign.left
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
            spacing: 4,
            children: [
              Flexible(
                child: Text(
                  c.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (active)
                Icon(
                  _ascending
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  size: 14,
                  color: theme.lightModeColor.prColor300,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rowWidget(
    ThemeProvider theme,
    List<_Col> cols,
    BookingsReportRow r,
    int index,
  ) {
    return Material(
      color: index.isOdd ? Colors.grey.shade50 : Colors.white,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => BookingDetailsPage(bookingUuid: r.booking.uuid),
            ),
          );
        },
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              for (final c in cols)
                SizedBox(
                  width: c.width,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Align(
                      alignment:
                          c.align == TextAlign.right
                              ? Alignment.centerRight
                              : c.align == TextAlign.left
                              ? Alignment.centerLeft
                              : Alignment.center,
                      child: c.cell(r, index),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _totalsRow(
    ThemeProvider theme,
    List<_Col> cols,
    BookingsReportTotals totals,
  ) {
    return Container(
      height: 46,
      color: theme.lightModeColor.prColor300.withAlpha(15),
      child: Row(
        children: [
          for (final c in cols)
            SizedBox(
              width: c.width,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Align(
                  alignment:
                      c.align == TextAlign.right
                          ? Alignment.centerRight
                          : c.align == TextAlign.left
                          ? Alignment.centerLeft
                          : Alignment.center,
                  child: Text(
                    c.totalText?.call(totals) ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _groupedList(ThemeProvider theme, List<BookingsReportGroup> groups) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    return ListView.builder(
      padding: const EdgeInsets.only(top: 10),
      itemCount: groups.length,
      itemBuilder: (context, idx) {
        final g = groups[idx];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 5)],
          ),
          child: ExpansionTile(
            initiallyExpanded: idx == 0,
            title: Text(
              '${g.label} (${g.rows.length})',
              style: TextStyle(
                fontSize: theme.mobileTexts.b2.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              'Total: ${money(g.totals.totalAmount)} · Paid: ${money(g.totals.amountPaid)} · Balance: ${money(g.totals.unpaidBalance)}',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
            children: [
              SizedBox(
                height: (g.rows.length * 52.0 + 96).clamp(160.0, 420.0),
                child: _table(theme, g.rows, g.totals),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _dropdownFilter<T>(
    ThemeProvider theme, {
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: Text(label),
          style: TextStyle(
            fontSize: theme.mobileTexts.b3.fontSize,
            color: Colors.black87,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
