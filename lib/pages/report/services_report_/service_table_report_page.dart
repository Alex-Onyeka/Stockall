import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/export/report_export_button.dart';
import 'package:stockall/pages/report/components/report_pager.dart';
import 'package:stockall/pages/report/services_report_/services_report_logic.dart';
import 'package:stockall/pages/services/components/service_record_badge.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/report_access.dart';

class ServiceTableReportPage extends StatefulWidget {
  final ServiceRecordState? initialState;

  const ServiceTableReportPage({
    super.key,
    this.initialState,
  });

  @override
  State<ServiceTableReportPage> createState() =>
      _ServiceTableReportPageState();
}

class _ServiceTableReportPageState
    extends State<ServiceTableReportPage> {
  static const int _pageSize = 50;

  final ServiceReportFilters _filters =
      ServiceReportFilters();
  final _searchCtrl = TextEditingController();
  final _hScroll = ScrollController();

  ServiceReportSortField _sortField =
      ServiceReportSortField.start;
  bool _ascending = false;
  bool _showFilters = false;
  bool _isAllTime = true;
  DateTimeRange? _range;
  int _page = 1;
  bool _loading = true;

  List<ServiceReportRow> _baseRows = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialState != null) {
      _filters.state = widget.initialState;
      _showFilters = true;
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _load(refresh: true),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _hScroll.dispose();
    super.dispose();
  }

  String get _rangeLabel {
    if (_isAllTime || _range == null) return 'All Time';
    if (formatDateTime(_range!.start) ==
        formatDateTime(_range!.end)) {
      return formatDateTime(_range!.start);
    }
    return '${formatDateTime(_range!.start)} - ${formatDateTime(_range!.end)}';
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

      _baseRows = ServicesReportBuilder.buildRows(
        records: recordsProv.records(),
        servicesByUuid: servicesByUuid,
        moneyOf: recordsProv.moneyOf,
        itemsCountOf:
            (uuid) =>
                recordsProv.ordersForRecord(uuid).length,
        categoryNames: catNames,
        departmentNames: deptNames,
        range: _isAllTime ? null : _range,
      );
      // Nobody in this period: the filter has nothing to show.
      if (!_baseRows.any(
        (r) => r.attendantKey == _filters.attendantKey,
      )) {
        _filters.attendantKey = null;
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDateRange(ThemeProvider theme) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2035, 12, 31),
      initialDateRange:
          _range ??
          DateTimeRange(
            start: DateTime.now().subtract(
              const Duration(days: 30),
            ),
            end: DateTime.now(),
          ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _isAllTime = false;
      _range = picked;
      _page = 1;
    });
    _load(refresh: false);
  }

  void _toggleSort(ServiceReportSortField field) {
    setState(() {
      if (_sortField == field) {
        _ascending = !_ascending;
      } else {
        _sortField = field;
        _ascending = false;
      }
      _page = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.services)) {
      return const ReportAccessDenied();
    }
    final theme = returnTheme(context);
    final primary = theme.lightModeColor.prColor300;
    final filtered = ServicesReportBuilder.sortRows(
      ServicesReportBuilder.applyFilters(
        _baseRows,
        _filters,
      ),
      field: _sortField,
      ascending: _ascending,
    );
    final totals = ServicesReportBuilder.computeTotals(
      filtered,
    );
    final totalPages = (filtered.length / _pageSize)
        .ceil()
        .clamp(1, 9999);
    final safePage = _page.clamp(1, totalPages);
    final pageRows =
        filtered
            .skip((safePage - 1) * _pageSize)
            .take(_pageSize)
            .toList();

    final services =
        returnServicesProvider(context: context).services;
    final categories =
        returnServiceCategoriesProvider(
          context: context,
        ).categories();
    final attendants =
        ServicesReportBuilder.attendantOptions(_baseRows);
    final dateFmt = DateFormat('d MMM yyyy, h:mm a');

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: appBar(
        context: context,
        title: 'Service Table Report',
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
                        rows: filtered,
                        rangeLabel: _rangeLabel,
                        range: _isAllTime ? null : _range,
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
              : Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  // Summary KPI Strip
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      12,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 10,
                        children: [
                          _SummaryChip(
                            label: 'Records',
                            value: '${totals.totalRecords}',
                            color: primary,
                          ),
                          _SummaryChip(
                            label: 'Total Revenue',
                            value: formatMoneyMid(
                              amount: totals.totalRevenue,
                              context: context,
                            ),
                            color: primary,
                          ),
                          _SummaryChip(
                            label: 'Collected',
                            value: formatMoneyMid(
                              amount: totals.totalPaid,
                              context: context,
                            ),
                            color: Colors.green.shade700,
                          ),
                          _SummaryChip(
                            label: 'Balance Due',
                            value: formatMoneyMid(
                              amount: totals.unpaidBalance,
                              context: context,
                            ),
                            color:
                                totals.unpaidBalance > 0.01
                                    ? Colors.red.shade700
                                    : Colors.green.shade700,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: Colors.grey.shade200,
                  ),

                  // Toolbar: Search + Date + Filters
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      10,
                      16,
                      10,
                    ),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment:
                          WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 240,
                          child: TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              isDense: true,
                              hintText:
                                  'Search service, customer, attendant...',
                              prefixIcon: const Icon(
                                Icons.search,
                                size: 18,
                              ),
                              suffixIcon:
                                  _searchCtrl
                                          .text
                                          .isNotEmpty
                                      ? IconButton(
                                        icon: const Icon(
                                          Icons.clear,
                                          size: 16,
                                        ),
                                        onPressed: () {
                                          _searchCtrl
                                              .clear();
                                          setState(() {
                                            _filters.search =
                                                '';
                                            _page = 1;
                                          });
                                        },
                                      )
                                      : null,
                              border: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(
                                      8,
                                    ),
                              ),
                            ),
                            onChanged: (v) {
                              setState(() {
                                _filters.search = v;
                                _page = 1;
                              });
                            },
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              () => _pickDateRange(theme),
                          icon: const Icon(
                            Icons.date_range,
                            size: 16,
                          ),
                          label: Text(_rangeLabel),
                        ),
                        if (!_isAllTime)
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _isAllTime = true;
                                _range = null;
                                _page = 1;
                              });
                              _load(refresh: false);
                            },
                            child: const Text('All Time'),
                          ),
                        FilterChip(
                          label: Text(
                            _filters.hasActive
                                ? 'Filters (Active)'
                                : 'Filters',
                          ),
                          selected:
                              _showFilters ||
                              _filters.hasActive,
                          onSelected:
                              (v) => setState(
                                () => _showFilters = v,
                              ),
                        ),
                        if (_filters.hasActive)
                          TextButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {
                                _filters.clear();
                                _page = 1;
                              });
                            },
                            child: const Text('Reset'),
                          ),
                      ],
                    ),
                  ),

                  // Expandable Filter Bar
                  if (_showFilters)
                    Container(
                      color: Colors.grey.shade100,
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        10,
                        16,
                        10,
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          SizedBox(
                            width: 160,
                            child: DropdownButtonFormField<
                              ServiceRecordState?
                            >(
                              value: _filters.state,
                              isDense: true,
                              decoration:
                                  const InputDecoration(
                                    labelText: 'State',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border:
                                        OutlineInputBorder(),
                                  ),
                              items: [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text('All States'),
                                ),
                                ...ServiceRecordState.values
                                    .map(
                                      (
                                        s,
                                      ) => DropdownMenuItem(
                                        value: s,
                                        child: Text(
                                          ServicesReportBuilder.stateLabel(
                                            s,
                                          ),
                                        ),
                                      ),
                                    ),
                              ],
                              onChanged:
                                  (v) => setState(() {
                                    _filters.state = v;
                                    _page = 1;
                                  }),
                            ),
                          ),
                          SizedBox(
                            width: 170,
                            child: DropdownButtonFormField<
                              ServiceReportPaymentFilter
                            >(
                              value: _filters.payment,
                              isDense: true,
                              decoration:
                                  const InputDecoration(
                                    labelText: 'Payment',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border:
                                        OutlineInputBorder(),
                                  ),
                              items:
                                  ServiceReportPaymentFilter
                                      .values
                                      .map(
                                        (p) =>
                                            DropdownMenuItem(
                                              value: p,
                                              child: Text(
                                                p.label,
                                              ),
                                            ),
                                      )
                                      .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() {
                                    _filters.payment = v;
                                    _page = 1;
                                  });
                                }
                              },
                            ),
                          ),
                          SizedBox(
                            width: 180,
                            child: DropdownButtonFormField<
                              String?
                            >(
                              value: _filters.serviceUuid,
                              isDense: true,
                              decoration:
                                  const InputDecoration(
                                    labelText: 'Service',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border:
                                        OutlineInputBorder(),
                                  ),
                              items: [
                                const DropdownMenuItem(
                                  value: null,
                                  child: Text(
                                    'All Services',
                                  ),
                                ),
                                ...services.map(
                                  (s) => DropdownMenuItem(
                                    value: s.uuid,
                                    child: Text(
                                      s.name,
                                      overflow:
                                          TextOverflow
                                              .ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged:
                                  (v) => setState(() {
                                    _filters.serviceUuid =
                                        v;
                                    _page = 1;
                                  }),
                            ),
                          ),
                          if (attendants.any(
                            (a) => a.$1.isNotEmpty,
                          ))
                            SizedBox(
                              width: 180,
                              child: DropdownButtonFormField<
                                String?
                              >(
                                initialValue:
                                    _filters.attendantKey,
                                isDense: true,
                                decoration:
                                    const InputDecoration(
                                      labelText:
                                          'Attendant',
                                      filled: true,
                                      fillColor:
                                          Colors.white,
                                      border:
                                          OutlineInputBorder(),
                                    ),
                                items: [
                                  const DropdownMenuItem(
                                    value: null,
                                    child: Text(
                                      'All Attendants',
                                    ),
                                  ),
                                  for (final (key, label)
                                      in attendants)
                                    DropdownMenuItem(
                                      value: key,
                                      child: Text(
                                        label,
                                        overflow:
                                            TextOverflow
                                                .ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged:
                                    (v) => setState(() {
                                      _filters
                                          .attendantKey = v;
                                      _page = 1;
                                    }),
                              ),
                            ),
                          if (categories.isNotEmpty)
                            SizedBox(
                              width: 180,
                              child: DropdownButtonFormField<
                                String?
                              >(
                                value:
                                    _filters.categoryUuid,
                                isDense: true,
                                decoration:
                                    const InputDecoration(
                                      labelText: 'Category',
                                      filled: true,
                                      fillColor:
                                          Colors.white,
                                      border:
                                          OutlineInputBorder(),
                                    ),
                                items: [
                                  const DropdownMenuItem(
                                    value: null,
                                    child: Text(
                                      'All Categories',
                                    ),
                                  ),
                                  ...categories.map(
                                    (c) => DropdownMenuItem(
                                      value: c.uuid,
                                      child: Text(
                                        c.name,
                                        overflow:
                                            TextOverflow
                                                .ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged:
                                    (v) => setState(() {
                                      _filters
                                          .categoryUuid = v;
                                      _page = 1;
                                    }),
                              ),
                            ),
                        ],
                      ),
                    ),

                  // Main Table
                  Expanded(
                    child:
                        pageRows.isEmpty
                            ? Center(
                              child: EmptyWidgetDisplayOnly(
                                title:
                                    'No Service Records Found',
                                subText:
                                    'Try adjusting your date range or filters.',
                                icon:
                                    Icons
                                        .design_services_outlined,
                                theme: theme,
                                height: 35,
                              ),
                            )
                            : Scrollbar(
                              controller: _hScroll,
                              thumbVisibility: true,
                              child: SingleChildScrollView(
                                controller: _hScroll,
                                scrollDirection:
                                    Axis.horizontal,
                                child: SingleChildScrollView(
                                  padding:
                                      const EdgeInsets.all(
                                        16,
                                      ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius:
                                          BorderRadius.circular(
                                            10,
                                          ),
                                      border: Border.all(
                                        color:
                                            Colors
                                                .grey
                                                .shade200,
                                      ),
                                    ),
                                    child: DataTable(
                                      headingRowColor:
                                          WidgetStateProperty.all(
                                            primary
                                                .withValues(
                                                  alpha:
                                                      0.08,
                                                ),
                                          ),
                                      columnSpacing: 18,
                                      columns: [
                                        DataColumn(
                                          label: const Text(
                                            'Service',
                                          ),
                                          onSort:
                                              (
                                                _,
                                                __,
                                              ) => _toggleSort(
                                                ServiceReportSortField
                                                    .serviceName,
                                              ),
                                        ),
                                        DataColumn(
                                          label: const Text(
                                            'Customer',
                                          ),
                                          onSort:
                                              (
                                                _,
                                                __,
                                              ) => _toggleSort(
                                                ServiceReportSortField
                                                    .customerName,
                                              ),
                                        ),
                                        const DataColumn(
                                          label: Text(
                                            'Attendant',
                                          ),
                                        ),
                                        const DataColumn(
                                          label: Text(
                                            'Category',
                                          ),
                                        ),
                                        DataColumn(
                                          label: const Text(
                                            'Start',
                                          ),
                                          onSort:
                                              (
                                                _,
                                                __,
                                              ) => _toggleSort(
                                                ServiceReportSortField
                                                    .start,
                                              ),
                                        ),
                                        const DataColumn(
                                          label: Text(
                                            'State',
                                          ),
                                        ),
                                        const DataColumn(
                                          label: Text(
                                            'Status',
                                          ),
                                        ),
                                        DataColumn(
                                          label: const Text(
                                            'Service Amt',
                                          ),
                                          numeric: true,
                                          onSort:
                                              (
                                                _,
                                                __,
                                              ) => _toggleSort(
                                                ServiceReportSortField
                                                    .serviceAmount,
                                              ),
                                        ),
                                        DataColumn(
                                          label: const Text(
                                            'Items',
                                          ),
                                          numeric: true,
                                          onSort:
                                              (
                                                _,
                                                __,
                                              ) => _toggleSort(
                                                ServiceReportSortField
                                                    .itemsAmount,
                                              ),
                                        ),
                                        DataColumn(
                                          label: const Text(
                                            'Total',
                                          ),
                                          numeric: true,
                                          onSort:
                                              (
                                                _,
                                                __,
                                              ) => _toggleSort(
                                                ServiceReportSortField
                                                    .totalAmount,
                                              ),
                                        ),
                                        DataColumn(
                                          label: const Text(
                                            'Paid',
                                          ),
                                          numeric: true,
                                          onSort:
                                              (
                                                _,
                                                __,
                                              ) => _toggleSort(
                                                ServiceReportSortField
                                                    .paid,
                                              ),
                                        ),
                                        DataColumn(
                                          label: const Text(
                                            'Balance',
                                          ),
                                          numeric: true,
                                          onSort:
                                              (
                                                _,
                                                __,
                                              ) => _toggleSort(
                                                ServiceReportSortField
                                                    .balance,
                                              ),
                                        ),
                                      ],
                                      rows:
                                          pageRows.map((
                                            row,
                                          ) {
                                            final color =
                                                serviceStateColor(
                                                  row.state,
                                                );
                                            return DataRow(
                                              onSelectChanged: (
                                                _,
                                              ) {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder:
                                                        (
                                                          _,
                                                        ) => ServiceRecordDetailsPage(
                                                          recordUuid:
                                                              row.record.uuid,
                                                        ),
                                                  ),
                                                ).then(
                                                  (
                                                    _,
                                                  ) => _load(
                                                    refresh:
                                                        false,
                                                  ),
                                                );
                                              },
                                              cells: [
                                                DataCell(
                                                  Text(
                                                    row
                                                        .record
                                                        .serviceName,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  row.customerAdditionalInfo ==
                                                          null
                                                      ? Text(
                                                        row.customerLabel,
                                                      )
                                                      : Column(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            row.customerLabel,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          ),
                                                          Text(
                                                            row.customerAdditionalInfo!,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize:
                                                                  theme
                                                                      .mobileTexts
                                                                      .b5
                                                                      .fontSize,
                                                              color:
                                                                  Colors
                                                                      .grey
                                                                      .shade600,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    row.attendantLabel,
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    row.categoryNames,
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    dateFmt.format(
                                                      row
                                                          .record
                                                          .start,
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal:
                                                          8,
                                                      vertical:
                                                          2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: color.withValues(
                                                        alpha:
                                                            0.12,
                                                      ),
                                                      borderRadius: BorderRadius.circular(
                                                        12,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      row.stateLabel,
                                                      style: TextStyle(
                                                        fontSize:
                                                            11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            color,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    row.customStatusLabel,
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    formatMoneyMid(
                                                      amount:
                                                          row.money.serviceAmount,
                                                      context:
                                                          context,
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    formatMoneyMid(
                                                      amount:
                                                          row.money.itemsTotal,
                                                      context:
                                                          context,
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    formatMoneyMid(
                                                      amount:
                                                          row.money.total,
                                                      context:
                                                          context,
                                                    ),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    formatMoneyMid(
                                                      amount:
                                                          row.money.paid,
                                                      context:
                                                          context,
                                                    ),
                                                    style: TextStyle(
                                                      color:
                                                          Colors.green.shade700,
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    formatMoneyMid(
                                                      amount:
                                                          row.money.owed,
                                                      context:
                                                          context,
                                                    ),
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color:
                                                          row.money.owed >
                                                                  0.01
                                                              ? Colors.red.shade700
                                                              : Colors.green.shade700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          }).toList(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                  ),

                  if (totalPages > 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                      ),
                      child: ReportPager(
                        page: safePage,
                        totalPages: totalPages,
                        totalCount: filtered.length,
                        firstIndex:
                            (safePage - 1) * _pageSize + 1,
                        lastIndex:
                            ((safePage - 1) * _pageSize +
                                pageRows.length),
                        itemLabel: 'records',
                        theme: theme,
                        onPage:
                            (p) =>
                                setState(() => _page = p),
                      ),
                    ),
                ],
              ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
