import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/pages/services/sold_services/sold_services_view.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Lists service records:
/// - When [serviceUuid] is null (e.g. from Total Products > Services > View Service Records),
///   shows all visible service records for the current day by default, with a date/range picker.
/// - When [serviceUuid] is provided (from Service Details > View Service Records),
///   shows all records for that service, with optional date/range filtering.
class ServiceRecordsPage extends StatefulWidget {
  final String? serviceUuid;
  final String? customerUuid;
  final String? customerName;

  const ServiceRecordsPage({
    super.key,
    this.serviceUuid,
    this.customerUuid,
    this.customerName,
  });

  @override
  State<ServiceRecordsPage> createState() =>
      _ServiceRecordsPageState();
}

class _ServiceRecordsPageState
    extends State<ServiceRecordsPage> {
  final TextEditingController _searchController =
      TextEditingController();
  ServiceRecordListTab _selectedTab =
      ServiceRecordListTab.all;
  String? _statusKey;
  DateTime? _dateSet;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  bool _isFetching = false;

  bool get _hasPickedDate =>
      _dateSet != null || _rangeStart != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fetchRecords();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchRecords() async {
    if (_isFetching) return;
    setState(() => _isFetching = true);
    try {
      await returnServiceRecordsProvider()
          .fetchServiceRecords();
    } finally {
      if (mounted) setState(() => _isFetching = false);
    }
  }

  void _openDatePicker(ThemeProvider theme) {
    if (_hasPickedDate) {
      setState(() {
        _dateSet = null;
        _rangeStart = null;
        _rangeEnd = null;
      });
      _fetchRecords();
      return;
    }

    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        setState(() {
          _dateSet = date;
          _rangeStart = null;
          _rangeEnd = null;
        });
        _fetchRecords();
      },
      rangeDate: (firstDate, lastDate) {
        if (firstDate == null || !mounted) return;
        final end = lastDate ?? DateTime.now();
        final start =
            firstDate.isAfter(end) ? end : firstDate;
        final finish =
            firstDate.isAfter(end) ? firstDate : end;
        setState(() {
          _dateSet = null;
          _rangeStart = start;
          _rangeEnd = finish;
        });
        _fetchRecords();
      },
    );
  }

  ({DateTime start, DateTime end})? _activeWindow(
    DateTime now,
  ) {
    if (_dateSet != null) {
      return (
        start: serviceDayStart(_dateSet!),
        end: serviceDayEnd(_dateSet!),
      );
    }
    if (_rangeStart != null) {
      final end = _rangeEnd ?? _rangeStart!;
      return (
        start: serviceDayStart(_rangeStart!),
        end: serviceDayEnd(end),
      );
    }
    // When showing all services (no specific serviceUuid or customerUuid), default to Today.
    if (widget.serviceUuid == null && widget.customerUuid == null) {
      return (
        start: serviceDayStart(now),
        end: serviceDayEnd(now),
      );
    }
    return null;
  }

  String _dateLabel(DateTime now) {
    if (_dateSet != null) {
      final isToday =
          serviceDayStart(_dateSet!) ==
          serviceDayStart(now);
      return isToday
          ? 'Today'
          : formatDateTime(_dateSet!);
    }
    if (_rangeStart != null) {
      final end = _rangeEnd ?? _rangeStart!;
      if (serviceDayStart(_rangeStart!) ==
          serviceDayStart(end)) {
        return formatDateTime(_rangeStart!);
      }
      return '${formatDateTime(_rangeStart!)} - ${formatDateTime(end)}';
    }
    return widget.serviceUuid == null
        ? 'Today'
        : 'All Dates';
  }

  void _openRecord(ServiceRecord record) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => ServiceRecordDetailsPage(
              recordUuid: record.uuid,
            ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _dateRow(ThemeProvider theme, DateTime now) {
    final isSet = _hasPickedDate;
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: Text(
            'Date: ${_dateLabel(now)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        if (authorization(
          authorized: Authorizations().viewDate,
        ))
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey(
                'serviceRecordsDatePickerButton',
              ),
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(5),
              onTap: () => _openDatePicker(theme),
              child: Padding(
                padding: const EdgeInsets.all(6.5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Text(
                      isSet ? 'Clear Date' : 'Set Date',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    DatePickerActionIcon(
                      isLoading: _isFetching,
                      hasDate: isSet,
                      size: 17,
                      color:
                          theme.lightModeColor.secColor100,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _statusMenu(
    ThemeProvider theme,
    List<ServiceRecord> allRecords,
    List<String> statuses,
  ) {
    final style = TextStyle(
      fontSize: theme.mobileTexts.b3.fontSize,
    );
    String labelFor(String key) {
      if (widget.serviceUuid != null) {
        return serviceStatusDefinition(
          key,
          widget.serviceUuid!,
        ).label;
      }
      final rec =
          allRecords
              .where((r) => r.serviceStatus == key)
              .firstOrNull;
      return serviceStatusDefinition(
        key,
        rec?.serviceUuid ?? '',
      ).label;
    }

    return PopupMenuButton<String>(
      key: const ValueKey('serviceRecordsStatusMenu'),
      tooltip: 'Filter by status',
      color: Colors.white,
      initialValue: _statusKey ?? '',
      onSelected:
          (key) => setState(
            () => _statusKey = key.isEmpty ? null : key,
          ),
      itemBuilder:
          (_) => [
            PopupMenuItem<String>(
              value: '',
              child: Text('All', style: style),
            ),
            for (final key in statuses)
              PopupMenuItem<String>(
                value: key,
                child: Text(labelFor(key), style: style),
              ),
          ],
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Status: ${_statusKey == null ? 'All' : labelFor(_statusKey!)}',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: theme.lightModeColor.prColor300,
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: theme.lightModeColor.prColor300,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ThemeProvider theme,
    bool isDesktop,
  ) {
    final now = DateTime.now();
    final recordsProvider = returnServiceRecordsProvider(
      context: context,
    );
    final customersByDept =
        returnShopProvider(context: context).userShop()?.customersByDepartment ==
        true;
    final allRecords =
        widget.customerUuid != null
            ? (customersByDept
                    ? recordsProvider.records()
                    : recordsProvider.recordsMain)
                .where((r) => r.customerUuid == widget.customerUuid)
                .toList()
            : widget.serviceUuid != null
            ? recordsProvider.recordsForService(
              widget.serviceUuid!,
            )
            : recordsProvider.records();

    final recordStatuses =
        {
          for (final r in allRecords)
            if (r.serviceStatus?.isNotEmpty == true)
              r.serviceStatus!,
        }.toList();
    if (_statusKey != null &&
        !recordStatuses.contains(_statusKey)) {
      _statusKey = null;
    }

    final window = _activeWindow(now);
    final shownRecords = filterServiceRecords(
      records: allRecords,
      tab: _selectedTab,
      statusKey: _statusKey,
      query: _searchController.text,
      now: now,
      window: window,
    );

    final totalValue = shownRecords.fold<double>(
      0,
      (sum, r) => sum + recordsProvider.moneyOf(r).total,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 20 : 15,
        10,
        isDesktop ? 20 : 15,
        15,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 38,
            child: TextField(
              key: const ValueKey('serviceRecordsSearch'),
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
              ),
              decoration: InputDecoration(
                hintText:
                    widget.serviceUuid == null
                        ? 'Search service, customer or note'
                        : 'Search customer or note',
                prefixIcon: const Icon(
                  Icons.search,
                  size: 18,
                ),
                suffixIcon:
                    _searchController.text.isEmpty
                        ? null
                        : IconButton(
                          icon: const Icon(
                            Icons.clear,
                            size: 18,
                          ),
                          onPressed:
                              () => setState(
                                _searchController.clear,
                              ),
                        ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(5),
                  borderSide: BorderSide(
                    color: Colors.grey.shade300,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(5),
                  borderSide: BorderSide(
                    color: Colors.grey.shade300,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _dateRow(theme, now),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${formatMoneyMid(amount: totalValue, context: context)} · '
                  '${shownRecords.length} record${shownRecords.length == 1 ? '' : 's'}',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (recordStatuses.isNotEmpty)
                _statusMenu(
                  theme,
                  allRecords,
                  recordStatuses,
                ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 6,
              children: [
                for (final entry in const [
                  (ServiceRecordListTab.all, 'All'),
                  (ServiceRecordListTab.active, 'Active'),
                  (
                    ServiceRecordListTab.upcoming,
                    'Scheduled',
                  ),
                  (
                    ServiceRecordListTab.ready,
                    'Ready for Pickup',
                  ),
                  (ServiceRecordListTab.overdue, 'Overdue'),
                  (ServiceRecordListTab.past, 'Past'),
                  (ServiceRecordListTab.unpaid, 'Unpaid'),
                ])
                  ChoiceChip(
                    label: Text(
                      entry.$2,
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                      ),
                    ),
                    selected: _selectedTab == entry.$1,
                    onSelected:
                        (_) => setState(
                          () => _selectedTab = entry.$1,
                        ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child:
                _isFetching && shownRecords.isEmpty
                    ? Center(
                      child: CircularProgressIndicator(
                        color:
                            theme.lightModeColor.prColor300,
                      ),
                    )
                    : shownRecords.isEmpty
                    ? EmptyWidgetDisplayOnly(
                      title: 'No Service Records',
                      subText:
                          allRecords.isEmpty
                              ? 'No service records have been created yet.'
                              : 'No service records match these dates and filter.',
                      icon: Icons.design_services_outlined,
                      theme: theme,
                      height: 35,
                    )
                    : ListView.separated(
                      itemCount: shownRecords.length,
                      separatorBuilder:
                          (_, __) =>
                              const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final rec = shownRecords[index];
                        return ServiceRecordTile(
                          key: ValueKey(
                            'serviceRecord-${rec.uuid}',
                          ),
                          record: rec,
                          money: recordsProvider.moneyOf(
                            rec,
                          ),
                          hasClash:
                              recordsProvider
                                  .clashesOf(rec)
                                  .isNotEmpty,
                          theme: theme,
                          onTap: () => _openRecord(rec),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Widget _refreshAction() {
    return Padding(
      padding: const EdgeInsets.only(right: 6.0),
      child: IconButton(
        tooltip: 'Refresh',
        mouseCursor: SystemMouseCursors.click,
        onPressed: _isFetching ? null : _fetchRecords,
        icon:
            _isFetching
                ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                : const Icon(Icons.refresh_rounded),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final service =
        widget.serviceUuid == null
            ? null
            : returnServicesProvider(context: context)
                .services
                .where((s) => s.uuid == widget.serviceUuid)
                .firstOrNull;
    final title =
        service != null
            ? 'Service Records · ${service.name}'
            : 'Service Records';
    final isDesktop =
        screenWidth(context) >= tabletScreenSmall;

    if (!isDesktop) {
      return Scaffold(
        appBar: appBar(
          context: context,
          title: title,
          widget: _refreshAction(),
        ),
        body: SafeArea(
          child: _buildBody(context, theme, false),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 760),
          margin: const EdgeInsets.symmetric(
            vertical: 30,
            horizontal: 20,
          ),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: const [
              BoxShadow(
                color: Color.fromARGB(39, 4, 1, 41),
                blurRadius: 10,
              ),
            ],
          ),
          child: Scaffold(
            backgroundColor: Colors.white,
            appBar: appBar(
              context: context,
              title: title,
              widget: _refreshAction(),
            ),
            body: _buildBody(context, theme, true),
          ),
        ),
      ),
    );
  }
}
