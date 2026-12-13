import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/export/report_export_button.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/components/report_pager.dart';
import 'package:stockall/pages/report/components/report_pill.dart';
import 'package:stockall/pages/report/components/report_range_fields.dart';
import 'package:stockall/pages/report/components/report_searchable_dropdown.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/components/receipts_report_filter_widgets.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/class/staff_report_table_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_env.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_export_spec.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_logic.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_model.dart'
    show docNumber;

class _Col {
  final StaffServicesSortField sort;
  final double width;
  final TextAlign align;
  final String Function(StaffServicesRow row) person;
  final String Function(StaffServiceTotal service) service;
  final String Function(StaffServicesTotals totals) total;

  const _Col({
    required this.sort,
    required this.width,
    required this.person,
    required this.service,
    required this.total,
    this.align = TextAlign.end,
  });

  String get label => staffServicesSortLabels[sort]!;
}

// One of the dropdown filters.
class _Choice {
  final String label;
  final Map<String, String> options;
  final String? value;
  final ValueChanged<String?> set;

  const _Choice({
    required this.label,
    required this.options,
    required this.value,
    required this.set,
  });
}

/// Shared body of Services by Staff (desktop + mobile): a row per
/// person, which opens to their services. Opened from the Staff
/// Report. Without the View Date permission the period is today.
class StaffServicesView extends StatefulWidget {
  final bool isDesktop;
  final ReceiptsReportPeriod? initialPeriod;

  /// Null in the app: [StaffServicesEnv.live] is used.
  final StaffServicesEnv? env;

  const StaffServicesView({
    super.key,
    required this.isDesktop,
    this.initialPeriod,
    this.env,
  });

  @override
  State<StaffServicesView> createState() => _StaffServicesViewState();
}

class _StaffServicesViewState extends State<StaffServicesView> {
  late final StaffServicesEnv _env;
  final _filters = StaffServicesFilters();
  final _searchCtrl = TextEditingController();
  final _hScroll = ScrollController();
  final _vScroll = ScrollController();

  StaffServicesSortField _sortField = StaffServicesSortField.name;
  bool _ascending = true;
  int _page = 1;
  bool _showFilters = false;
  bool _toolbarIsOpen = false;

  // People whose services are shown.
  final _open = <String>{};

  late ReceiptsReportPeriod _period;
  late StaffReportAccess _access;

  bool _loading = true;
  String? _error;

  // Sales changed since [_lines] was read.
  bool _stale = false;

  // Every service the user may see, and the filtered, sorted people in
  // the period (all pages).
  List<StaffServiceLine> _lines = [];
  List<StaffServicesRow> _rows = [];

  List<_Choice> _choices = [];

  @override
  void initState() {
    super.initState();
    _env = widget.env ?? StaffServicesEnv.live();
    _access = _env.access(context);
    _period =
        _access.canPickDate
            ? (widget.initialPeriod ?? ReceiptsReportPeriod.today())
            : _access.initialPeriod();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load(refreshFromStore: true);
    });
  }

  // Runs when a provider the page listens to changes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stale = true;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _hScroll.dispose();
    _vScroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // data
  // ---------------------------------------------------------------

  Future<void> _load({required bool refreshFromStore}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _env.load(
        context,
        refreshFromStore: refreshFromStore,
        period: _period,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _readLines();
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  void _readLines() {
    _stale = false;
    _access = _env.access(context);
    _lines = StaffServices.lines(source: _env.source(), access: _access);
    _recompute();
  }

  void _recompute() {
    _choices = _buildChoices();
    // A choice whose last service is gone is dropped.
    var dropped = false;
    for (final choice in _choices) {
      if (choice.value != null && !choice.options.containsKey(choice.value)) {
        choice.set(null);
        dropped = true;
      }
    }
    if (dropped) _choices = _buildChoices();
    _rows = StaffServices.rows(
      _lines.where((l) => l.inPeriod(_period) && _filters.matches(l)),
      sortField: _sortField,
      ascending: _ascending,
    );
  }

  List<_Choice> _buildChoices() => [
    // Without View All Transactions everything here is the user's own.
    if (_access.canViewAllTransactions)
      _Choice(
        label: 'Staff',
        options: StaffServices.options(
          _lines,
          key: (l) => l.staffKey,
          label: (l) => l.staffName,
          last: unassignedStaffFilter,
        ),
        value: _filters.staffKey,
        set: (v) => _filters.staffKey = v,
      ),
    _Choice(
      label: 'Service',
      options: StaffServices.options(
        _lines,
        key: (l) => l.serviceKey,
        label: (l) => l.serviceName,
      ),
      value: _filters.serviceKey,
      set: (v) => _filters.serviceKey = v,
    ),
    _Choice(
      label: 'Status',
      options: StaffServices.options(
        _lines,
        key: (l) => l.statusKey,
        label:
            (l) =>
                l.statusKey == staffServicesNoneKey
                    ? 'No Status'
                    : _env.statusLabel(l.statusKey, l.serviceKey),
        last: staffServicesNoneKey,
      ),
      value: _filters.statusKey,
      set: (v) => _filters.statusKey = v,
    ),
    if (_access.departmentsEnabled)
      _Choice(
        label: 'Department',
        options: StaffServices.options(
          _lines,
          key: (l) => l.departmentKey,
          label: (l) => l.departmentName,
          last: staffServicesNoneKey,
        ),
        value: _filters.departmentKey,
        set: (v) => _filters.departmentKey = v,
      ),
  ];

  ReportExportSpec _exportSpec() => staffServicesExportSpec(
    rows: _rows,
    search: _filters.search,
    filterLabels: {
      for (final choice in _choices)
        if (choice.value != null) choice.label: choice.options[choice.value]!,
    },
    sortField: _sortField,
    ascending: _ascending,
    period: _period,
    currency: currencySymbol(context: context),
  );

  void _apply(VoidCallback change, {bool resetPage = true}) {
    setState(() {
      change();
      if (resetPage) _page = 1;
      _recompute();
    });
  }

  void _goToPage(int page) {
    _apply(() => _page = page, resetPage: false);
    if (_vScroll.hasClients) _vScroll.jumpTo(0);
  }

  void _setSort(StaffServicesSortField field) {
    _apply(() {
      if (_sortField == field) {
        _ascending = !_ascending;
      } else {
        _sortField = field;
        // Names A-Z; counts and amounts largest first.
        _ascending = field == StaffServicesSortField.name;
      }
    });
  }

  /// Clears the search and filters only: the period and sort stay.
  void _resetAll() {
    _searchCtrl.clear();
    _apply(_filters.clearAll);
  }

  void _setPeriod(ReceiptsReportPeriod period) {
    _apply(() => _period = period);
    if (!period.isAllTime) _load(refreshFromStore: false);
  }

  // ---------------------------------------------------------------
  // build
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    // Listen, so new sales, statuses and staff show.
    _env.listen(context);
    if (_stale && !_loading && _error == null) {
      try {
        _readLines();
      } catch (e) {
        _error = e.toString();
      }
    }

    final data = StaffServices.paginate(_rows, _page);
    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Services by Staff',
        widget: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(10),
              onTap: _loading ? null : () => _load(refreshFromStore: true),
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
        padding: EdgeInsets.symmetric(horizontal: widget.isDesktop ? 20 : 12),
        child: Column(
          children: [
            const SizedBox(height: 8),
            _toolbar(theme),
            if (_showFilters) _filterPanel(theme),
            _activeChips(theme),
            _notes(),
            Expanded(child: _content(theme, data)),
            if (!_loading && _error == null)
              ReportPager(
                theme: theme,
                page: data.page,
                totalPages: data.totalPages,
                totalCount: data.totalCount,
                firstIndex: data.firstIndex,
                lastIndex: data.lastIndex,
                itemLabel: 'rows',
                onPage: _goToPage,
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _content(ThemeProvider theme, StaffServicesPageData data) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: theme.lightModeColor.errorColor200,
            ),
            Text(
              'The report could not be generated.',
              style: TextStyle(
                fontSize: theme.mobileTexts.b2.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _load(refreshFromStore: false),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (data.totalCount == 0) {
      final hasFilters = _filters.hasAnything;
      return SingleChildScrollView(
        padding: const EdgeInsets.only(top: 60),
        child: EmptyWidgetDisplayOnly(
          title: hasFilters ? 'No Matching Services' : 'Empty List',
          subText:
              hasFilters
                  ? 'No service matches your search and filters'
                  : 'No services in this period',
          theme: theme,
          height: 35,
          icon: Icons.clear,
          altAction: hasFilters ? _resetAll : null,
          altActionText: hasFilters ? 'Clear all filters' : null,
          altIcon: hasFilters ? Icons.filter_alt_off : null,
        ),
      );
    }
    return _table(theme, data);
  }

  // ---------------------------------------------------------------
  // toolbar / filters
  // ---------------------------------------------------------------

  Widget _toolbar(ThemeProvider theme) {
    final active = _filters.activeCount;
    return Wrap(
      spacing: 2,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 6.0),
          child: SizedBox(
            width: widget.isDesktop ? 320 : double.infinity,
            height: 38,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => _apply(() => _filters.search = v),
                    decoration: InputDecoration(
                      hintText: 'Search staff or service',
                      hintStyle: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                      ),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon:
                          _searchCtrl.text.isEmpty
                              ? null
                              : IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _apply(() => _filters.search = '');
                                },
                              ),
                      contentPadding: EdgeInsets.zero,
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(5),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                if (screenWidth(context) < mobileScreen) ...[
                  const SizedBox(width: 5),
                  InkWell(
                    onTap:
                        () => setState(() => _toolbarIsOpen = !_toolbarIsOpen),
                    mouseCursor: SystemMouseCursors.click,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10.0, 6, 6, 6),
                      child: Row(
                        spacing: 1,
                        children: [
                          Text(
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                            ),
                            _toolbarIsOpen ? 'Hide' : 'View',
                          ),
                          Icon(
                            _toolbarIsOpen
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_toolbarIsOpen || screenWidth(context) >= mobileScreen) ...[
          // Scrolls on narrow screens, where a range label is wider
          // than the page.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ReceiptsReportPeriodButton(
              theme: theme,
              period: _period,
              enabled: _access.canPickDate,
              onChanged: _setPeriod,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 6.0, right: 5),
            child: ReportPill(
              theme: theme,
              icon: Icons.tune_rounded,
              label: active == 0 ? 'Filters' : 'Filters ($active)',
              highlighted: _showFilters || active > 0,
              onTap: () => setState(() => _showFilters = !_showFilters),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: ReportExportButton(
              showRollWidthEntries: false,
              buildSpec: _exportSpec,
            ),
          ),
          if (_filters.hasAnything)
            ReportPill(
              theme: theme,
              icon: Icons.filter_alt_off,
              label: 'Reset All Filters',
              onTap: _resetAll,
              color: theme.lightModeColor.prColor300,
            ),
        ],
      ],
    );
  }

  Widget _filterPanel(ThemeProvider theme) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 5)],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Two to a row on phones.
          final half = (constraints.maxWidth - 8) / 2;
          return Wrap(
            spacing: 8,
            runSpacing: 12,
            children: [
              for (final choice in _choices)
                ReportLabeledField(
                  label: choice.label,
                  width: half < 200 ? half : 200,
                  child: ReportSearchableDropdown<String?>(
                    title: choice.label,
                    value: choice.value,
                    options: [
                      const ReportSearchableOption(value: null, label: 'All'),
                      for (final option in choice.options.entries)
                        ReportSearchableOption<String?>(
                          value: option.key,
                          label: option.value,
                        ),
                    ],
                    onChanged: (v) => _apply(() => choice.set(v)),
                    theme: theme,
                    searchHint: 'Search ${choice.label.toLowerCase()}...',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _activeChips(ThemeProvider theme) {
    final active = _choices.where((choice) => choice.value != null);
    if (active.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final choice in active)
              InputChip(
                label: Text(
                  '${choice.label}: ${choice.options[choice.value]}',
                  style: const TextStyle(fontSize: 10),
                ),
                onDeleted: () => _apply(() => choice.set(null)),
                deleteIcon: const Icon(Icons.close, size: 12),
                visualDensity: VisualDensity.compact,
                backgroundColor: theme.lightModeColor.prColor300.withAlpha(25),
                side: BorderSide.none,
              ),
          ],
        ),
      ),
    );
  }

  Widget _notes() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline_rounded,
              size: 13,
              color: Colors.grey.shade600,
            ),
          ),
          Expanded(
            child: Text(
              staffServicesNotes(period: _period).join('\n'),
              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // table
  // ---------------------------------------------------------------

  List<_Col> _columns() {
    final wide = widget.isDesktop;
    String money(double v) => _env.money(context, v);
    return [
      _Col(
        sort: StaffServicesSortField.name,
        width: wide ? 280 : 170,
        align: TextAlign.start,
        person: (r) => r.name,
        service: (s) => s.name,
        total: (t) => '${t.staff} staff',
      ),
      _Col(
        sort: StaffServicesSortField.count,
        width: wide ? 120 : 95,
        person: (r) => '${r.count}',
        service: (s) => '${s.count}',
        total: (t) => '${t.count}',
      ),
      _Col(
        sort: StaffServicesSortField.quantity,
        width: wide ? 150 : 115,
        person: (r) => docNumber(r.quantity),
        service: (s) => s.quantityLabel,
        total: (t) => docNumber(t.quantity),
      ),
      _Col(
        sort: StaffServicesSortField.value,
        width: wide ? 170 : 130,
        person: (r) => money(r.value),
        service: (s) => money(s.value),
        total: (t) => money(t.value),
      ),
      _Col(
        sort: StaffServicesSortField.unpaid,
        width: wide ? 170 : 130,
        person: (r) => money(r.unpaid),
        service: (s) => money(s.unpaid),
        total: (t) => money(t.unpaid),
      ),
    ];
  }

  Widget _header(ThemeProvider theme, _Col c, double width) {
    final accent = theme.lightModeColor.prColor300;
    final isSorted = c.sort == _sortField;
    return SizedBox(
      width: width,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () => _setSort(c.sort),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment:
                c.align == TextAlign.start
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.end,
            spacing: 3,
            children: [
              Flexible(
                child: Text(
                  c.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                    color: isSorted ? accent : Colors.black87,
                  ),
                ),
              ),
              Icon(
                isSorted
                    ? (_ascending
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded)
                    : Icons.unfold_more_rounded,
                size: 14,
                color: isSorted ? accent : Colors.grey,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // [leading] goes before the first cell.
  Widget _cells(
    ThemeProvider theme,
    List<_Col> cols,
    double spare,
    String Function(_Col c) text, {
    bool bold = false,
    Widget? leading,
  }) {
    return Row(
      children: [
        for (final (i, c) in cols.indexed)
          SizedBox(
            width: c.width + (i == 0 ? spare : 0),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  if (i == 0 && leading != null) leading,
                  Expanded(
                    child: Text(
                      text(c),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: c.align,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                        color: bold ? Colors.black87 : Colors.grey.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _personRow(
    ThemeProvider theme,
    List<_Col> cols,
    double spare,
    StaffServicesRow row,
  ) {
    final isOpen = _open.contains(row.key);
    return Material(
      color: Colors.white,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        hoverColor: theme.lightModeColor.prColor300.withAlpha(20),
        onTap:
            () => setState(() {
              if (!_open.remove(row.key)) _open.add(row.key);
            }),
        child: Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
          ),
          child: _cells(
            theme,
            cols,
            spare,
            (c) => c.person(row),
            bold: true,
            leading: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(
                isOpen
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 20,
                color: Colors.grey.shade700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _serviceRow(
    ThemeProvider theme,
    List<_Col> cols,
    double spare,
    StaffServiceTotal service,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
      ),
      child: _cells(
        theme,
        cols,
        spare,
        (c) => c.service(service),
        leading: const SizedBox(width: 24),
      ),
    );
  }

  Widget _table(ThemeProvider theme, StaffServicesPageData data) {
    final cols = _columns();
    final tableWidth = cols.fold<double>(0, (sum, c) => sum + c.width);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: const [
            BoxShadow(color: Color(0x14000000), blurRadius: 12),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The names take the width the figures don't need.
            final spare =
                constraints.maxWidth > tableWidth
                    ? constraints.maxWidth - tableWidth
                    : 0.0;
            final rows = [
              for (final row in data.rows) ...[
                _personRow(theme, cols, spare, row),
                if (_open.contains(row.key))
                  for (final service in row.services)
                    _serviceRow(theme, cols, spare, service),
              ],
            ];
            return Scrollbar(
              controller: _vScroll,
              thumbVisibility: true,
              notificationPredicate:
                  (notif) => notif.metrics.axis == Axis.vertical,
              child: Scrollbar(
                controller: _hScroll,
                thumbVisibility: true,
                notificationPredicate:
                    (notif) => notif.metrics.axis == Axis.horizontal,
                child: SingleChildScrollView(
                  controller: _hScroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth + spare,
                    height: constraints.maxHeight,
                    child: Column(
                      children: [
                        Container(
                          height: 48,
                          color: theme.lightModeColor.prColor300.withAlpha(22),
                          child: Row(
                            children: [
                              for (final (i, c) in cols.indexed)
                                _header(
                                  theme,
                                  c,
                                  c.width + (i == 0 ? spare : 0),
                                ),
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
                              itemExtent: 48,
                              itemBuilder: (context, i) => rows[i],
                            ),
                          ),
                        ),
                        const Divider(height: 1, thickness: 1),
                        // Totals of every filtered row, on all pages.
                        Container(
                          height: 46,
                          color: theme.lightModeColor.prColor300.withAlpha(25),
                          child: _cells(
                            theme,
                            cols,
                            spare,
                            (c) => c.total(StaffServicesTotals.of(_rows)),
                            bold: true,
                          ),
                        ),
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
}
