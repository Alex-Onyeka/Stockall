import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/business_sessions_report/class/session_report_export_spec.dart';
import 'package:stockall/pages/report/business_sessions_report/class/session_report_logic.dart';
import 'package:stockall/pages/report/business_sessions_report/components/session_detail_page.dart';
import 'package:stockall/pages/report/business_sessions_report/session_analysis/session_analysis_page.dart';
import 'package:stockall/pages/report/components/export/report_export_button.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/components/report_pager.dart';
import 'package:stockall/pages/report/components/report_period_loader.dart';
import 'package:stockall/pages/report/components/report_pill.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/customer_account_receipts_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/drafts_provider.dart';
import 'package:stockall/providers/expenses_provider.dart';
import 'package:stockall/providers/inventory_updates_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/production_folder/materials_item_history_provider.dart';
import 'package:stockall/providers/production_folder/materials_usage_provider.dart';
import 'package:stockall/providers/production_folder/production_item_history_provider.dart';
import 'package:stockall/providers/production_folder/production_record_provider.dart';
import 'package:stockall/providers/purchase_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

class _SCol {
  final String label;
  final double width;
  final SessionSortField? sort;
  final TextAlign align;
  final Widget Function(SessionReportRow row) cell;
  final Widget Function(SessionReportTotals totals)? total;

  const _SCol({
    required this.label,
    required this.width,
    required this.cell,
    this.sort,
    this.align = TextAlign.center,
    this.total,
  });
}

class _SGCol {
  final String label;
  final double width;
  final SessionGroupSortField? sort;
  final TextAlign align;
  final Widget Function(SessionGroupRow row) cell;
  final Widget Function(SessionReportTotals totals)? total;

  const _SGCol({
    required this.label,
    required this.width,
    required this.cell,
    this.sort,
    this.align = TextAlign.center,
    this.total,
  });
}

/// Unified Business Session Report page combining:
/// - Tab 0: Sessions Table (styled after ReceiptsReportMainView)
/// - Tab 1: Session Analysis (styled after ItemSalesAnalysisView)
class SessionReportsView extends StatefulWidget {
  const SessionReportsView({super.key});

  @override
  State<SessionReportsView> createState() => _SessionReportsViewState();
}

class _SessionReportsViewState extends State<SessionReportsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final SessionReportFilters _filters = SessionReportFilters();
  final _searchCtrl = TextEditingController();
  final _revMinCtrl = TextEditingController();
  final _revMaxCtrl = TextEditingController();
  final _hScroll = ScrollController();
  final _vScroll = ScrollController();

  late DateTime _startDate;
  late DateTime _endDate;
  SessionSortField _sortField = SessionSortField.openedAt;
  bool _ascending = false;
  SessionGroupBy _groupBy = SessionGroupBy.off;
  SessionGroupSortField _groupSortField = SessionGroupSortField.salesRevenue;
  bool _groupAscending = false;
  int _page = 1;
  bool _showFilters = false;
  bool _toolbarIsOpen = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _endDate = today;
    _startDate = today.subtract(const Duration(days: 6));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load(forceRefresh: false);
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    _revMinCtrl.dispose();
    _revMaxCtrl.dispose();
    _hScroll.dispose();
    _vScroll.dispose();
    super.dispose();
  }

  Future<void> _load({required bool forceRefresh}) async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final sid = returnShopProvider().userShop()?.shopId;
      if (sid != null) {
        await Future.wait([
          returnBusinessSessionProviderSingle().loadSessionsForDateRange(
            sid,
            startDate: _startDate,
            endDate: _endDate,
            forceRefresh: forceRefresh,
          ),
          loadReceiptsForReportPeriod(
            context,
            period: ReceiptsReportPeriod.range(_startDate, _endDate),
            refreshFromStore: forceRefresh,
          ),
        ]);
      }
      if (forceRefresh && mounted) {
        await RefreshFunctions(context).getInvoices();
        if (mounted) await RefreshFunctions(context).getExpenses();
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _periodLabel() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sevenAgo = today.subtract(const Duration(days: 6));
    if (_startDate == sevenAgo && _endDate == today) return 'Last 7 Days';
    if (_startDate == today && _endDate == today) return 'Today';
    if (_startDate == _endDate) {
      return DateFormat('MMM d, yyyy').format(_startDate);
    }
    return '${DateFormat('MMM d').format(_startDate)} – ${DateFormat('MMM d, yyyy').format(_endDate)}';
  }

  void _pickDateRange(ThemeProvider theme) {
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        final d = DateTime(date.year, date.month, date.day);
        setState(() {
          _startDate = d;
          _endDate = d;
          _page = 1;
        });
        _load(forceRefresh: false);
      },
      rangeDate: (start, end) {
        if (start == null || end == null || !mounted) return;
        setState(() {
          _startDate = DateTime(start.year, start.month, start.day);
          _endDate = DateTime(end.year, end.month, end.day);
          _page = 1;
        });
        _load(forceRefresh: false);
      },
    );
  }

  void _toggleSort(SessionSortField f) {
    setState(() {
      if (_sortField == f) {
        _ascending = !_ascending;
      } else {
        _sortField = f;
        _ascending =
            f == SessionSortField.department ||
            f == SessionSortField.openedBy ||
            f == SessionSortField.status;
      }
      _page = 1;
    });
  }

  void _toggleGroupSort(SessionGroupSortField f) {
    setState(() {
      if (_groupSortField == f) {
        _groupAscending = !_groupAscending;
      } else {
        _groupSortField = f;
        _groupAscending = f == SessionGroupSortField.name;
      }
      _page = 1;
    });
  }

  void _resetFilters() {
    _searchCtrl.clear();
    _revMinCtrl.clear();
    _revMaxCtrl.clear();
    setState(() {
      _filters.reset();
      _page = 1;
    });
  }

  String _money(num v) => formatMoneyBig(amount: v.toDouble(), context: context);

  TextStyle _cellStyle(
    ThemeProvider theme, {
    bool bold = false,
    Color? color,
  }) => TextStyle(
    fontSize: theme.mobileTexts.b3.fontSize,
    fontWeight: bold ? FontWeight.bold : FontWeight.w500,
    color: color ?? Colors.black87,
  );

  Widget _txt(
    ThemeProvider theme,
    String text, {
    TextAlign align = TextAlign.center,
    Color? color,
    bool bold = false,
  }) => Text(
    text,
    textAlign: align,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: _cellStyle(theme, bold: bold, color: color),
  );

  Alignment _alignment(TextAlign a) {
    switch (a) {
      case TextAlign.left:
      case TextAlign.start:
        return Alignment.centerLeft;
      case TextAlign.right:
      case TextAlign.end:
        return Alignment.centerRight;
      default:
        return Alignment.center;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shop = context.watch<ShopProvider>().userShop();
    final manageDepts = shop?.manageDepartments == true;
    final depts = context.watch<DepartmentProvider>().departments;
    final sessionProvider = context.watch<BusinessSessionProvider>();
    final isDesktop = screenWidth(context) >= tabletScreen;
    final isAnalysisTab = _tabCtrl.index == 1;

    final sessions =
        sessionProvider
            .sessionsForDateRange(_startDate, _endDate)
            .where((s) => canUserAccessSessionDepartment(s.departmentUuid))
            .toList();

    final baseRows = SessionReportBuilder.buildRows(
      sessions: sessions,
      manageDepartments: manageDepts,
      perDepartmentSessions: shop?.isPerDepartmentSessions == true,
      receipts: context.watch<ReceiptsProvider>().receipts,
      invoices: context.watch<InvoicesProvider>().invoicesMain,
      orders: context.watch<OrdersProvider>().orders,
      expenses: context.watch<ExpensesProvider>().expensesMain,
      purchases: context.watch<PurchaseProvider>().purchases,
      bookings: context.watch<BookingRecordsProvider>().bookings(),
      productions: context.watch<ProductionRecordsProvider>().productionRecords,
      usages: context.watch<MaterialsUsageProvider>().productionMaterialsUsage,
      drafts: context.watch<DraftsProvider>().drafts,
      customerReceipts:
          context.watch<CustomerAccountReceiptsProvider>().customerAccountReceipts,
      inventoryUpdates:
          context.watch<InventoryUpdatesProvider>().inventoryUpdates,
      materialHistories:
          context.watch<MaterialsItemHistoryProvider>().materialsItemHistories,
      productionHistories:
          context.watch<ProductionItemHistoryProvider>().productionItemHistories,
    );

    final openedByChoices =
        baseRows.map((r) => r.openedByLabel).toSet().toList()..sort();

    final sortedRows = SessionReportBuilder.filterAndSort(
      rows: baseRows,
      filters: _filters,
      sortField: _sortField,
      ascending: _ascending,
    );

    final grouped = _groupBy != SessionGroupBy.off;
    final sortedGroups =
        grouped
            ? SessionReportBuilder.sortGroups(
              SessionReportBuilder.buildGroups(sortedRows, _groupBy),
              field: _groupSortField,
              ascending: _groupAscending,
            )
            : const <SessionGroupRow>[];

    final pageResult =
        grouped ? null : SessionReportBuilder.paginate(sortedRows, _page);
    final groupPageResult =
        grouped
            ? SessionReportBuilder.paginateGroups(
              sortedGroups,
              _page,
              sortedRows,
            )
            : null;
    final totals = grouped ? groupPageResult!.totals : pageResult!.totals;

    ReportExportSpec exportSpec() => sessionReportExportSpec(
      rows: sortedRows,
      groups: sortedGroups,
      groupBy: isAnalysisTab ? SessionGroupBy.off : _groupBy,
      periodLabel: _periodLabel(),
      startDate: _startDate,
      endDate: _endDate,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: appBar(
        context: context,
        title: 'Business Session Report',
        backAction: () => Navigator.of(context).pop(),
        widget: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _loading ? null : () => _load(forceRefresh: true),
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
      body: Column(
        children: [
          // ── Tab Switcher (Sessions Table | Session Analysis) ─────────────
          Container(
            color: Colors.white,
            padding: EdgeInsets.symmetric(horizontal: isDesktop ? 20 : 12),
            child: TabBar(
              controller: _tabCtrl,
              labelColor: theme.lightModeColor.prColor300,
              unselectedLabelColor: Colors.grey.shade600,
              indicatorColor: theme.lightModeColor.prColor300,
              indicatorWeight: 2.5,
              labelStyle: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: theme.mobileTexts.b3.fontSize,
              ),
              tabs: const [
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Icon(Icons.table_rows_outlined, size: 16),
                      Text('Sessions Table'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Icon(Icons.analytics_outlined, size: 16),
                      Text('Session Analysis'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Receipts-style Toolbar ──────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 20 : 12,
              10,
              isDesktop ? 20 : 12,
              6,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 6,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!isAnalysisTab)
                    SizedBox(
                      width:
                          screenWidth(context) < mobileScreen
                              ? double.infinity
                              : 250,
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) {
                                setState(() {
                                  _filters.search = v;
                                  _page = 1;
                                });
                              },
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                hintText: 'Search dept, staff...',
                                prefixIcon: const Icon(Icons.search, size: 18),
                                suffixIcon:
                                    _searchCtrl.text.isEmpty
                                        ? null
                                        : IconButton(
                                          icon: const Icon(
                                            Icons.close,
                                            size: 16,
                                          ),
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
                          if (screenWidth(context) < mobileScreen)
                            IconButton(
                              icon: Icon(
                                _toolbarIsOpen
                                    ? Icons.keyboard_arrow_up
                                    : Icons.keyboard_arrow_down,
                              ),
                              onPressed:
                                  () => setState(
                                    () => _toolbarIsOpen = !_toolbarIsOpen,
                                  ),
                            ),
                        ],
                      ),
                    ),
                  if (isAnalysisTab ||
                      _toolbarIsOpen ||
                      screenWidth(context) > mobileScreen) ...[
                    ReportPill(
                      theme: theme,
                      icon: Icons.date_range_outlined,
                      label: _periodLabel(),
                      highlighted: true,
                      onTap:
                          authorization(authorized: Authorizations().viewDate)
                              ? () => _pickDateRange(theme)
                              : null,
                    ),
                    ReportPill(
                      theme: theme,
                      icon: Icons.tune_rounded,
                      label:
                          _filters.activeCount == 0
                              ? 'Filters'
                              : 'Filters (${_filters.activeCount})',
                      highlighted: _showFilters || _filters.activeCount > 0,
                      onTap: () => setState(() => _showFilters = !_showFilters),
                    ),
                    if (!isAnalysisTab)
                      PopupMenuButton<SessionGroupBy>(
                        color: Colors.white,
                        tooltip: 'Group rows',
                        onSelected: (g) {
                          setState(() {
                            _groupBy = g;
                            _page = 1;
                          });
                        },
                        itemBuilder:
                            (_) =>
                                SessionGroupBy.values
                                    .map(
                                      (g) => PopupMenuItem<SessionGroupBy>(
                                        value: g,
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              g.label,
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b3
                                                        .fontSize,
                                                fontWeight:
                                                    _groupBy == g
                                                        ? FontWeight.bold
                                                        : null,
                                              ),
                                            ),
                                            if (_groupBy == g)
                                              const Icon(Icons.check, size: 17),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                        child: ReportPill(
                          theme: theme,
                          icon: Icons.workspaces_outline,
                          label:
                              _groupBy == SessionGroupBy.off
                                  ? 'Group By'
                                  : 'Group: ${_groupBy.label}',
                          highlighted: _groupBy != SessionGroupBy.off,
                          onTap: null,
                        ),
                      ),
                    ReportExportButton(
                      showRollWidthEntries: false,
                      buildSpec: exportSpec,
                    ),
                  ],
                ],
              ),
            ),
          ),

          // ── Receipts-style Collapsible Filter Panel ──────────────────────
          if (_showFilters)
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 20 : 12,
                vertical: 6,
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: const [
                    BoxShadow(color: Color(0x14000000), blurRadius: 5),
                  ],
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (manageDepts)
                      Builder(
                        builder: (_) {
                          final accessibleDepts =
                              depts
                                  .where(
                                    (d) =>
                                        canUserAccessSessionDepartment(d.uuid),
                                  )
                                  .toList();
                          final validKeys = {
                            if (canUserAccessSessionDepartment(null)) '__MAIN__',
                            ...accessibleDepts.map((d) => d.uuid),
                          };
                          final safeDeptVal =
                              validKeys.contains(_filters.departmentKey)
                                  ? _filters.departmentKey
                                  : null;
                          return DropdownButton<String?>(
                            value: safeDeptVal,
                            hint: const Text('All Departments'),
                            underline: const SizedBox.shrink(),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All Departments'),
                              ),
                              if (canUserAccessSessionDepartment(null))
                                DropdownMenuItem(
                                  value: '__MAIN__',
                                  child: Text(
                                    sessionScopeDisplayName(
                                      manageDepartments: manageDepts,
                                    ),
                                  ),
                                ),
                              ...accessibleDepts.map(
                                (d) => DropdownMenuItem(
                                  value: d.uuid,
                                  child: Text(d.name),
                                ),
                              ),
                            ],
                            onChanged:
                                (v) => setState(() {
                                  _filters.departmentKey = v;
                                  _page = 1;
                                }),
                          );
                        },
                      ),
                    DropdownButton<String?>(
                      value: _filters.status,
                      hint: const Text('All Statuses'),
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                          value: null,
                          child: Text('All Statuses'),
                        ),
                        DropdownMenuItem(
                          value: BusinessSessionStatus.open,
                          child: Text('Open'),
                        ),
                        DropdownMenuItem(
                          value: BusinessSessionStatus.closed,
                          child: Text('Closed'),
                        ),
                      ],
                      onChanged:
                          (v) => setState(() {
                            _filters.status = v;
                            _page = 1;
                          }),
                    ),
                    if (openedByChoices.isNotEmpty)
                      DropdownButton<String?>(
                        value:
                            openedByChoices.contains(_filters.openedBy)
                                ? _filters.openedBy
                                : null,
                        hint: const Text('Opened By: All'),
                        underline: const SizedBox.shrink(),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Opened By: All'),
                          ),
                          ...openedByChoices.map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          ),
                        ],
                        onChanged:
                            (v) => setState(() {
                              _filters.openedBy = v;
                              _page = 1;
                            }),
                      ),
                    SizedBox(
                      width: 115,
                      child: TextField(
                        controller: _revMinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Min Rev',
                          border: OutlineInputBorder(),
                        ),
                        onChanged:
                            (v) => setState(() {
                              _filters.minRevenue = double.tryParse(v);
                              _page = 1;
                            }),
                      ),
                    ),
                    SizedBox(
                      width: 115,
                      child: TextField(
                        controller: _revMaxCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Max Rev',
                          border: OutlineInputBorder(),
                        ),
                        onChanged:
                            (v) => setState(() {
                              _filters.maxRevenue = double.tryParse(v);
                              _page = 1;
                            }),
                      ),
                    ),
                    if (_filters.activeCount > 0 ||
                        _filters.search.isNotEmpty)
                      TextButton(
                        onPressed: _resetFilters,
                        child: const Text('Reset Filters'),
                      ),
                  ],
                ),
              ),
            ),

          if (_loading) const LinearProgressIndicator(minHeight: 2),

          // ── Tab Body ─────────────────────────────────────────────────────
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                // Tab 0: Sessions Table (Receipts Report style)
                _buildTableTab(
                  theme: theme,
                  isDesktop: isDesktop,
                  sortedRows: sortedRows,
                  grouped: grouped,
                  pageResult: pageResult,
                  groupPageResult: groupPageResult,
                  totals: totals,
                ),
                // Tab 1: Session Analysis (Item Sales Analysis style)
                SessionAnalysisView(
                  isDesktop: isDesktop,
                  rows: sortedRows,
                  periodLabel: _periodLabel(),
                  departmentsEnabled: manageDepts,
                  hasActiveFilters:
                      _filters.activeCount > 0 || _filters.search.isNotEmpty,
                  onClearFilters: _resetFilters,
                  onSelectDepartment: (deptKey) {
                    setState(() {
                      _filters.departmentKey = deptKey;
                      _page = 1;
                    });
                    _tabCtrl.animateTo(0);
                  },
                  onSelectStaff: (staffName) {
                    setState(() {
                      _filters.openedBy = staffName;
                      _page = 1;
                    });
                    _tabCtrl.animateTo(0);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableTab({
    required ThemeProvider theme,
    required bool isDesktop,
    required List<SessionReportRow> sortedRows,
    required bool grouped,
    required SessionReportPage? pageResult,
    required SessionGroupPage? groupPageResult,
    required SessionReportTotals totals,
  }) {
    if (sortedRows.isEmpty) {
      return Center(
        child: EmptyWidgetDisplayOnly(
          theme: theme,
          height: 35,
          icon: Icons.timelapse_rounded,
          title: 'No Business Sessions',
          subText:
              (_filters.activeCount > 0 || _filters.search.isNotEmpty)
                  ? 'No business session matches your filters'
                  : 'No business sessions found for ${_periodLabel()}.',
          altAction:
              (_filters.activeCount > 0 || _filters.search.isNotEmpty)
                  ? _resetFilters
                  : null,
          altActionText:
              (_filters.activeCount > 0 || _filters.search.isNotEmpty)
                  ? 'Clear all filters'
                  : null,
          altIcon:
              (_filters.activeCount > 0 || _filters.search.isNotEmpty)
                  ? Icons.filter_alt_off
                  : null,
        ),
      );
    }

    final currentPage = grouped ? groupPageResult!.page : pageResult!.page;
    final totalPages =
        grouped ? groupPageResult!.totalPages : pageResult!.totalPages;
    final totalCount =
        grouped ? groupPageResult!.totalItems : pageResult!.totalItems;
    final pageLen =
        grouped ? groupPageResult!.groups.length : pageResult!.rows.length;
    final firstIdx =
        totalCount == 0
            ? 0
            : ((currentPage - 1) * SessionReportBuilder.pageSize) + 1;
    final lastIdx = totalCount == 0 ? 0 : firstIdx + pageLen - 1;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 20 : 12),
      child: Column(
        children: [
          const SizedBox(height: 6),
          Expanded(
            child:
                grouped
                    ? _buildGroupTable(
                      theme: theme,
                      rows: groupPageResult!.groups,
                      totals: totals,
                    )
                    : _buildSessionTable(
                      theme: theme,
                      rows: pageResult!.rows,
                      totals: totals,
                    ),
          ),
          ReportPager(
            theme: theme,
            page: currentPage,
            totalPages: totalPages,
            totalCount: totalCount,
            firstIndex: firstIdx,
            lastIndex: lastIdx,
            itemLabel: grouped ? 'groups' : 'sessions',
            onPage: (p) => setState(() => _page = p),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionTable({
    required ThemeProvider theme,
    required List<SessionReportRow> rows,
    required SessionReportTotals totals,
  }) {
    final dtFmt = DateFormat('MMM d, h:mm a');
    Widget bold(String t, {Color? color}) =>
        _txt(theme, t, bold: true, color: color);

    final cols = <_SCol>[
      _SCol(
        label: 'Department / Scope',
        width: 175,
        sort: SessionSortField.department,
        align: TextAlign.start,
        cell: (r) => _txt(theme, r.scopeLabel, align: TextAlign.start, bold: true),
        total: (t) => bold('Total (${t.sessionsCount})'),
      ),
      _SCol(
        label: 'Status',
        width: 95,
        sort: SessionSortField.status,
        cell:
            (r) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: r.isOpen ? Colors.green.shade50 : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                r.statusLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color:
                      r.isOpen ? Colors.green.shade700 : Colors.grey.shade700,
                ),
              ),
            ),
        total: (t) => bold('${t.openCount}/${t.closedCount}'),
      ),
      _SCol(
        label: 'Opened At',
        width: 150,
        sort: SessionSortField.openedAt,
        cell: (r) => _txt(theme, dtFmt.format(r.session.openedAt.toLocal())),
      ),
      _SCol(
        label: 'Closed At',
        width: 150,
        sort: SessionSortField.closedAt,
        cell:
            (r) => _txt(
              theme,
              r.session.closedAt != null
                  ? dtFmt.format(r.session.closedAt!.toLocal())
                  : 'Active',
              color: r.isOpen ? Colors.green.shade700 : null,
            ),
      ),
      _SCol(
        label: 'Duration',
        width: 95,
        sort: SessionSortField.duration,
        cell: (r) => _txt(theme, r.durationLabel),
        total: (t) => bold(SessionReportBuilder.formatDuration(t.avgDuration)),
      ),
      _SCol(
        label: 'Opened By',
        width: 140,
        sort: SessionSortField.openedBy,
        align: TextAlign.start,
        cell: (r) => _txt(theme, r.openedByLabel, align: TextAlign.start),
      ),
      _SCol(
        label: 'Closed By',
        width: 140,
        align: TextAlign.start,
        cell: (r) => _txt(theme, r.closedByLabel, align: TextAlign.start),
      ),
      _SCol(
        label: 'Sales',
        width: 80,
        sort: SessionSortField.salesCount,
        cell: (r) => _txt(theme, '${r.receipts.length}'),
        total: (t) => bold('${t.salesCount}'),
      ),
      _SCol(
        label: 'Sales Revenue',
        width: 145,
        sort: SessionSortField.salesRevenue,
        cell: (r) => bold(_money(r.salesRevenue)),
        total: (t) => bold(_money(t.salesRevenue)),
      ),
      _SCol(
        label: 'Expenses',
        width: 130,
        sort: SessionSortField.expensesTotal,
        cell:
            (r) => _txt(
              theme,
              _money(r.expensesTotal),
              color: r.expensesTotal > 0 ? Colors.red.shade700 : null,
            ),
        total: (t) => bold(_money(t.expensesTotal), color: Colors.red.shade700),
      ),
      _SCol(
        label: 'Net Cash',
        width: 145,
        sort: SessionSortField.netCashFlow,
        cell:
            (r) => bold(
              _money(r.netCashFlow),
              color:
                  r.netCashFlow >= 0
                      ? Colors.green.shade700
                      : Colors.red.shade700,
            ),
        total:
            (t) => bold(
              _money(t.netCashFlow),
              color:
                  t.netCashFlow >= 0
                      ? Colors.green.shade700
                      : Colors.red.shade700,
            ),
      ),
      _SCol(
        label: 'Records',
        width: 90,
        sort: SessionSortField.totalRecords,
        cell: (r) => _txt(theme, '${r.totalRecordsCount}'),
        total: (t) => bold('${t.totalRecordsCount}'),
      ),
    ];

    final totalWidth = cols.fold<double>(0, (s, c) => s + c.width);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Scrollbar(
        controller: _hScroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _hScroll,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: totalWidth,
            child: Column(
              children: [
                // Header (ReceiptsReport style)
                Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Row(
                    children: [
                      for (final c in cols)
                        InkWell(
                          onTap:
                              c.sort != null
                                  ? () => _toggleSort(c.sort!)
                                  : null,
                          child: SizedBox(
                            width: c.width,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    c.align == TextAlign.start
                                        ? MainAxisAlignment.start
                                        : MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      c.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: theme.mobileTexts.b3.fontSize,
                                        color:
                                            (c.sort != null &&
                                                    c.sort == _sortField)
                                                ? theme.lightModeColor.prColor300
                                                : Colors.black87,
                                      ),
                                    ),
                                  ),
                                  if (c.sort != null &&
                                      c.sort == _sortField) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      _ascending
                                          ? Icons.arrow_upward_rounded
                                          : Icons.arrow_downward_rounded,
                                      size: 14,
                                      color: theme.lightModeColor.prColor300,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // Rows
                Expanded(
                  child: Scrollbar(
                    controller: _vScroll,
                    thumbVisibility: true,
                    child: ListView.builder(
                      controller: _vScroll,
                      itemCount: rows.length,
                      itemBuilder: (_, idx) {
                        final r = rows[idx];
                        return Material(
                          color: idx.isEven ? Colors.white : Colors.grey.shade50,
                          child: InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => SessionDetailReportPage(
                                        session: r.session,
                                      ),
                                ),
                              );
                            },
                            child: Container(
                              height: 46,
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: Colors.grey.shade100,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  for (final c in cols)
                                    SizedBox(
                                      width: c.width,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Align(
                                          alignment: _alignment(c.align),
                                          child: c.cell(r),
                                        ),
                                      ),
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
                // Totals footer row (ReceiptsReport style)
                Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: theme.lightModeColor.prColor300.withAlpha(25),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(10),
                    ),
                  ),
                  child: Row(
                    children: [
                      for (final c in cols)
                        SizedBox(
                          width: c.width,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Align(
                              alignment: _alignment(c.align),
                              child:
                                  c.total?.call(totals) ??
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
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

  Widget _buildGroupTable({
    required ThemeProvider theme,
    required List<SessionGroupRow> rows,
    required SessionReportTotals totals,
  }) {
    Widget bold(String t, {Color? color}) =>
        _txt(theme, t, bold: true, color: color);
    final cols = <_SGCol>[
      _SGCol(
        label: _groupBy.label,
        width: 220,
        sort: SessionGroupSortField.name,
        align: TextAlign.start,
        cell: (g) => _txt(theme, g.name, align: TextAlign.start, bold: true),
        total: (t) => bold('Total'),
      ),
      _SGCol(
        label: 'Sessions',
        width: 100,
        sort: SessionGroupSortField.sessionsCount,
        cell: (g) => _txt(theme, '${g.sessionsCount}'),
        total: (t) => bold('${t.sessionsCount}'),
      ),
      _SGCol(
        label: 'Sales',
        width: 90,
        cell: (g) => _txt(theme, '${g.salesCount}'),
        total: (t) => bold('${t.salesCount}'),
      ),
      _SGCol(
        label: 'Sales Revenue',
        width: 150,
        sort: SessionGroupSortField.salesRevenue,
        cell: (g) => bold(_money(g.salesRevenue)),
        total: (t) => bold(_money(t.salesRevenue)),
      ),
      _SGCol(
        label: 'Expenses',
        width: 135,
        sort: SessionGroupSortField.expensesTotal,
        cell:
            (g) => _txt(
              theme,
              _money(g.expensesTotal),
              color: g.expensesTotal > 0 ? Colors.red.shade700 : null,
            ),
        total: (t) => bold(_money(t.expensesTotal), color: Colors.red.shade700),
      ),
      _SGCol(
        label: 'Net Cash',
        width: 145,
        sort: SessionGroupSortField.netCashFlow,
        cell:
            (g) => bold(
              _money(g.netCashFlow),
              color:
                  g.netCashFlow >= 0
                      ? Colors.green.shade700
                      : Colors.red.shade700,
            ),
        total:
            (t) => bold(
              _money(t.netCashFlow),
              color:
                  t.netCashFlow >= 0
                      ? Colors.green.shade700
                      : Colors.red.shade700,
            ),
      ),
      _SGCol(
        label: 'Records',
        width: 100,
        sort: SessionGroupSortField.totalRecords,
        cell: (g) => _txt(theme, '${g.totalRecordsCount}'),
        total: (t) => bold('${t.totalRecordsCount}'),
      ),
    ];

    final totalWidth = cols.fold<double>(0, (s, c) => s + c.width);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Scrollbar(
        controller: _hScroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _hScroll,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: totalWidth,
            child: Column(
              children: [
                Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Row(
                    children: [
                      for (final c in cols)
                        InkWell(
                          onTap:
                              c.sort != null
                                  ? () => _toggleGroupSort(c.sort!)
                                  : null,
                          child: SizedBox(
                            width: c.width,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    c.align == TextAlign.start
                                        ? MainAxisAlignment.start
                                        : MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      c.label,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: theme.mobileTexts.b3.fontSize,
                                        color:
                                            (c.sort != null &&
                                                    c.sort == _groupSortField)
                                                ? theme.lightModeColor.prColor300
                                                : Colors.black87,
                                      ),
                                    ),
                                  ),
                                  if (c.sort != null &&
                                      c.sort == _groupSortField) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      _groupAscending
                                          ? Icons.arrow_upward_rounded
                                          : Icons.arrow_downward_rounded,
                                      size: 14,
                                      color: theme.lightModeColor.prColor300,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, idx) {
                      final g = rows[idx];
                      return Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: idx.isEven ? Colors.white : Colors.grey.shade50,
                          border: Border(
                            bottom: BorderSide(color: Colors.grey.shade100),
                          ),
                        ),
                        child: Row(
                          children: [
                            for (final c in cols)
                              SizedBox(
                                width: c.width,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Align(
                                    alignment: _alignment(c.align),
                                    child: c.cell(g),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: theme.lightModeColor.prColor300.withAlpha(25),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(10),
                    ),
                  ),
                  child: Row(
                    children: [
                      for (final c in cols)
                        SizedBox(
                          width: c.width,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Align(
                              alignment: _alignment(c.align),
                              child:
                                  c.total?.call(totals) ??
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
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
}
