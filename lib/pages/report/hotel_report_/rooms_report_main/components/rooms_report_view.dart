import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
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
import 'package:stockall/pages/report/components/report_pager.dart';
import 'package:stockall/pages/report/components/report_pill.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_export_spec.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_logic.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

class _Col {
  final String label;
  final double width;
  final RoomsSortField? sort;
  final TextAlign align;
  final Widget Function(RoomsReportRow row, int index) cell;
  final String Function(RoomsReportTotals t)? totalText;

  const _Col({
    required this.label,
    required this.width,
    required this.cell,
    this.sort,
    this.align = TextAlign.center,
    this.totalText,
  });
}

class RoomsReportView extends StatefulWidget {
  final bool isDesktop;
  final String? initialCategoryKey;
  final String? initialStatusName;

  const RoomsReportView({
    super.key,
    required this.isDesktop,
    this.initialCategoryKey,
    this.initialStatusName,
  });

  @override
  State<RoomsReportView> createState() => _RoomsReportViewState();
}

class _RoomsReportViewState extends State<RoomsReportView> {
  static const int _pageSize = 50;

  final RoomsReportFilters _filters = RoomsReportFilters();
  final _searchCtrl = TextEditingController();
  final _minRevCtrl = TextEditingController();
  final _maxRevCtrl = TextEditingController();
  final _hScroll = ScrollController();
  final _vScroll = ScrollController();

  RoomsSortField _sortField = RoomsSortField.name;
  bool _ascending = true;
  RoomsGroupBy _groupBy = RoomsGroupBy.off;
  int _page = 1;
  bool _showFilters = false;
  bool _isAllTime = true;
  DateTimeRange? _range;
  BusinessSession? _selectedSession;
  bool _loading = true;
  String? _error;

  List<RoomsReportRow> _baseRows = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialCategoryKey != null) {
      _filters.categoryKey = widget.initialCategoryKey;
    }
    if (widget.initialStatusName != null) {
      for (final s in RoomStatus.values) {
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
    _minRevCtrl.dispose();
    _maxRevCtrl.dispose();
    _hScroll.dispose();
    _vScroll.dispose();
    super.dispose();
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
        await returnRoomServiceRecordsProvider().getRecords();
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
      final allServices = returnRoomServiceRecordsProvider().history();
      final services =
          _selectedSession == null
              ? allServices
              : allServices.where(
                (s) => sessionMatchesRecord(
                  session: _selectedSession!,
                  recordSessionUuid: null,
                  recordCreatedAt: s.service.time,
                ),
              );
      _baseRows = RoomsReportBuilder.buildRows(
        rooms: roomsProvider.rooms(),
        bookings: bookings,
        statusOf: roomsProvider.statusOf,
        moneyOf: (b) => bookingsProvider.bookingMoneyFor(b, index: orderIdx),
        categoryNames: _categoryNames,
        departmentNames: _departmentNames,
        attendantNames: _attendantNames,
        services: services,
        range: _isAllTime ? null : _range,
      );
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  List<RoomsReportRow> get _filteredRows =>
      RoomsReportBuilder.applyFiltersAndSort(
        rows: _baseRows,
        filters: _filters,
        sortField: _sortField,
        ascending: _ascending,
      );

  ReportExportSpec _exportSpec(List<RoomsReportRow> rows) {
    return roomsReportExportSpec(
      rows: rows,
      filters: _filters,
      sortField: _sortField,
      ascending: _ascending,
      groupBy: _groupBy,
      rangeLabel: _rangeLabel,
      range: _isAllTime ? null : _range,
      categoryNames: _categoryNames,
      departmentNames: _departmentNames,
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
          _page = 1;
        });
        _load(refresh: false);
      },
      rangeDate: (start, end) {
        if (start == null || end == null || !mounted) return;
        setState(() {
          _isAllTime = false;
          _range = DateTimeRange(start: start, end: end);
          _page = 1;
        });
        _load(refresh: false);
      },
    );
  }

  void _toggleSort(RoomsSortField field) {
    setState(() {
      if (_sortField == field) {
        _ascending = !_ascending;
      } else {
        _sortField = field;
        _ascending =
            field == RoomsSortField.name ||
            field == RoomsSortField.status ||
            field == RoomsSortField.category;
      }
      _page = 1;
    });
  }

  void _resetAll() {
    _searchCtrl.clear();
    _minRevCtrl.clear();
    _maxRevCtrl.clear();
    setState(() {
      _filters.reset();
      _isAllTime = true;
      _range = null;
      _page = 1;
    });
    _load(refresh: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final rows = _filteredRows;
    final totals = RoomsReportBuilder.computeTotals(rows);
    final groups =
        _groupBy == RoomsGroupBy.off
            ? const <RoomsReportGroup>[]
            : RoomsReportBuilder.groupRows(
              rows: rows,
              groupBy: _groupBy,
              categoryNames: _categoryNames,
              departmentNames: _departmentNames,
              attendantNames: _attendantNames,
            );
    final bounds = reportPageBounds(rows.length, _page, pageSize: _pageSize);

    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Rooms Report',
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
            if (!_loading && _groupBy == RoomsGroupBy.off && rows.isNotEmpty)
              ReportPager(
                theme: theme,
                page: bounds.page,
                totalPages: bounds.pages,
                totalCount: rows.length,
                firstIndex: bounds.start + 1,
                lastIndex: bounds.end,
                itemLabel: 'rooms',
                onPage: (p) => setState(() => _page = p),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _toolbar(ThemeProvider theme, List<RoomsReportRow> rows) {
    final accent = theme.lightModeColor.prColor300;
    final activeCount =
        (_filters.status != null ? 1 : 0) +
        (_filters.categoryKey != null ? 1 : 0) +
        (_filters.attendantKey != null ? 1 : 0) +
        (_filters.departmentKey != null ? 1 : 0) +
        (_filters.minRevenue != null || _filters.maxRevenue != null ? 1 : 0);

    return Wrap(
      spacing: 6,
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
              hintText: 'Search room, category, attendant...',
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
        ReportPill(
          theme: theme,
          icon: Icons.date_range_outlined,
          label: _rangeLabel,
          highlighted: !_isAllTime,
          onTap: () => _pickDateRange(theme),
        ),
        SessionFilterButton(
          selectedSession: _selectedSession,
          initialDate: _range?.start,
          onChanged: (s) {
            setState(() {
              _selectedSession = s;
              if (s != null) {
                _isAllTime = true;
                _range = null;
              }
              _page = 1;
            });
            _load(refresh: false);
          },
        ),
        ReportPill(
          theme: theme,
          icon: Icons.tune_rounded,
          label: activeCount == 0 ? 'Filters' : 'Filters ($activeCount)',
          highlighted: _showFilters || activeCount > 0,
          onTap: () => setState(() => _showFilters = !_showFilters),
        ),
        PopupMenuButton<RoomsGroupBy>(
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
                for (final g in RoomsGroupBy.values)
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
                            fontWeight: _groupBy == g ? FontWeight.bold : null,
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
                _groupBy == RoomsGroupBy.off
                    ? 'Group by'
                    : 'Group: ${_groupBy.label}',
            highlighted: _groupBy != RoomsGroupBy.off,
          ),
        ),
        ReportExportButton(
          showRollWidthEntries: false,
          buildSpec: () => _exportSpec(rows),
        ),
        if (_filters.hasActiveFilters || !_isAllTime)
          ReportPill(
            theme: theme,
            icon: Icons.filter_alt_off,
            label: 'Reset Filter',
            color: accent,
            onTap: _resetAll,
          ),
      ],
    );
  }

  Widget _filterPanel(ThemeProvider theme) {
    final categories = returnRoomCategoriesProvider().categoriesMain;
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
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _dropdownFilter<RoomStatus?>(
            theme,
            label: 'Status',
            value: _filters.status,
            items: [
              const DropdownMenuItem(value: null, child: Text('All Statuses')),
              for (final s in RoomStatus.values)
                DropdownMenuItem(
                  value: s,
                  child: Text(RoomsReportBuilder.statusText(s)),
                ),
            ],
            onChanged:
                (v) => setState(() {
                  _filters.status = v;
                  _page = 1;
                }),
          ),
          _dropdownFilter<String?>(
            theme,
            label: 'Category',
            value: _filters.categoryKey,
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('All Categories'),
              ),
              const DropdownMenuItem(
                value: '__none__',
                child: Text('Uncategorized'),
              ),
              for (final c in categories)
                DropdownMenuItem(value: c.uuid, child: Text(c.name)),
            ],
            onChanged:
                (v) => setState(() {
                  _filters.categoryKey = v;
                  _page = 1;
                }),
          ),
          _dropdownFilter<String?>(
            theme,
            label: 'Attendant',
            value: _filters.attendantKey,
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
                  _filters.attendantKey = v;
                  _page = 1;
                }),
          ),
          if (_departmentsEnabled)
            _dropdownFilter<String?>(
              theme,
              label: 'Department',
              value: _filters.departmentKey,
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
                    _filters.departmentKey = v;
                    _page = 1;
                  }),
            ),
          SizedBox(
            width: 130,
            child: TextField(
              controller: _minRevCtrl,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                setState(() {
                  _filters.minRevenue = double.tryParse(v.trim());
                  _page = 1;
                });
              },
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Min Revenue',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 130,
            child: TextField(
              controller: _maxRevCtrl,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                setState(() {
                  _filters.maxRevenue = double.tryParse(v.trim());
                  _page = 1;
                });
              },
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Max Revenue',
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
        'Status: ${RoomsReportBuilder.statusText(_filters.status!)}',
        () => setState(() {
          _filters.status = null;
          _page = 1;
        }),
      );
    }
    if (_filters.categoryKey != null) {
      addChip(
        'Category: ${_filters.categoryKey == '__none__' ? 'Uncategorized' : (_categoryNames[_filters.categoryKey] ?? '')}',
        () => setState(() {
          _filters.categoryKey = null;
          _page = 1;
        }),
      );
    }
    if (_filters.attendantKey != null) {
      addChip(
        'Attendant: ${_filters.attendantKey == '__none__' ? 'Unassigned' : (_attendantNames[_filters.attendantKey] ?? '')}',
        () => setState(() {
          _filters.attendantKey = null;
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
    List<RoomsReportRow> rows,
    RoomsReportTotals totals,
    List<RoomsReportGroup> groups,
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
          title: 'No Rooms Found',
          subText: 'No rooms match the selected filters.',
          icon: Icons.hotel_outlined,
          theme: theme,
          height: 30,
        ),
      );
    }
    if (_groupBy != RoomsGroupBy.off) {
      return _groupedList(theme, groups);
    }
    final pageRows = rows.sublist(bounds.start, bounds.end);
    return _table(theme, pageRows, totals);
  }

  List<_Col> _columns(ThemeProvider theme) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    return [
      _Col(
        label: 'Room',
        width: 160,
        sort: RoomsSortField.name,
        align: TextAlign.left,
        cell:
            (r, _) => Text(
              r.room.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
        totalText: (t) => 'TOTAL (${t.roomCount})',
      ),
      _Col(
        label: 'Status',
        width: 110,
        sort: RoomsSortField.status,
        cell:
            (r, _) => Text(
              r.statusLabel,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.w600,
                color:
                    r.status == RoomStatus.available
                        ? Colors.green.shade700
                        : r.status == RoomStatus.booked
                        ? Colors.orange.shade700
                        : Colors.red.shade600,
              ),
            ),
      ),
      _Col(
        label: 'Category',
        width: 140,
        sort: RoomsSortField.category,
        cell:
            (r, _) => Text(
              r.categoryNames,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
      ),
      _Col(
        label: 'Attendants',
        width: 140,
        cell:
            (r, _) => Text(
              r.attendantNames,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
      ),
      _Col(
        label: 'Default Rate',
        width: 140,
        sort: RoomsSortField.defaultRate,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              '${money(r.defaultRate)} (${r.defaultRateLabel})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
      ),
      _Col(
        label: 'Bookings',
        width: 90,
        sort: RoomsSortField.totalBookings,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              '${r.totalBookings}',
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => '${t.totalBookings}',
      ),
      _Col(
        label: 'Room Services',
        width: 130,
        sort: RoomsSortField.roomServices,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              '${r.roomServices}',
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => '${t.roomServices}',
      ),
      _Col(
        label: 'Hours',
        width: 80,
        sort: RoomsSortField.billedHours,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              '${r.billedHours}',
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => '${t.billedHours}',
      ),
      _Col(
        label: 'Room Rev.',
        width: 120,
        sort: RoomsSortField.roomRevenue,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.roomRevenue),
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => money(t.roomRevenue),
      ),
      _Col(
        label: 'Orders Rev.',
        width: 120,
        sort: RoomsSortField.ordersRevenue,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.ordersRevenue),
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => money(t.ordersRevenue),
      ),
      _Col(
        label: 'Total Rev.',
        width: 130,
        sort: RoomsSortField.totalRevenue,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.totalRevenue),
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
        totalText: (t) => money(t.totalRevenue),
      ),
      _Col(
        label: 'Paid',
        width: 120,
        sort: RoomsSortField.totalPaid,
        align: TextAlign.right,
        cell:
            (r, _) => Text(
              money(r.totalPaid),
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
        totalText: (t) => money(t.totalPaid),
      ),
      _Col(
        label: 'Balance',
        width: 120,
        sort: RoomsSortField.unpaidBalance,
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
    ];
  }

  Widget _table(
    ThemeProvider theme,
    List<RoomsReportRow> rows,
    RoomsReportTotals totals,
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
    RoomsReportRow r,
    int index,
  ) {
    return Material(
      color: index.isOdd ? Colors.grey.shade50 : Colors.white,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RoomDetailsPage(roomUuid: r.room.uuid),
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
    RoomsReportTotals totals,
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

  Widget _groupedList(ThemeProvider theme, List<RoomsReportGroup> groups) {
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
              'Bookings: ${g.totals.totalBookings} · Revenue: ${money(g.totals.totalRevenue)} · Paid: ${money(g.totals.totalPaid)}',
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
