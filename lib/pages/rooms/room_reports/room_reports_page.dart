import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_room_reports/room_report.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/major/desktop_page_container.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/product_filter_button.dart';
import 'package:stockall/pages/rooms/room_reports/components/room_report_dialogs.dart';
import 'package:stockall/providers/theme_provider.dart';

class RoomReportsPage extends StatefulWidget {
  final String? initialRoomUuid;
  final String? initialRoomName;
  const RoomReportsPage({
    super.key,
    this.initialRoomUuid,
    this.initialRoomName,
  });

  @override
  State<RoomReportsPage> createState() => _RoomReportsPageState();
}

class _RoomReportsPageState extends State<RoomReportsPage> {
  final TextEditingController _searchController = TextEditingController();
  // 0 = All, 1 = With Booking, 2 = Room Only
  int _selectedFilter = 0;
  DateTime? _selectedDate;
  DateTime? _rangeStartDate;
  DateTime? _rangeEndDate;

  bool get _hasDateFilter => _selectedDate != null || _rangeStartDate != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      returnRoomReportsProvider().getReports();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearDateFilter() {
    setState(() {
      _selectedDate = null;
      _rangeStartDate = null;
      _rangeEndDate = null;
    });
  }

  String _dateLabel() {
    if (_selectedDate != null) {
      return formatDateWithDay(_selectedDate!);
    }
    if (_rangeStartDate != null) {
      final end = _rangeEndDate ?? DateTime.now();
      return '${formatDateWithDay(_rangeStartDate!)} - ${formatDateWithDay(end)}';
    }
    return '';
  }

  void _openDatePicker(ThemeProvider theme) {
    if (_hasDateFilter) {
      _clearDateFilter();
      return;
    }
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        setState(() {
          _selectedDate = date;
          _rangeStartDate = null;
          _rangeEndDate = null;
        });
      },
      rangeDate: (firstDate, lastDate) {
        if (firstDate == null || !mounted) return;
        setState(() {
          _selectedDate = null;
          _rangeStartDate = firstDate;
          _rangeEndDate = lastDate ?? DateTime.now();
        });
      },
    );
  }

  List<RoomReport> _filtered(List<RoomReport> source) {
    final q = _searchController.text.trim().toLowerCase();
    return source.where((r) {
      if (widget.initialRoomUuid != null &&
          r.roomUuid != widget.initialRoomUuid) {
        return false;
      }
      if (_selectedFilter == 1 && !r.hasBooking) return false;
      if (_selectedFilter == 2 && r.hasBooking) return false;

      if (_selectedDate != null) {
        final d = r.reportTime;
        if (d.year != _selectedDate!.year ||
            d.month != _selectedDate!.month ||
            d.day != _selectedDate!.day) {
          return false;
        }
      } else if (_rangeStartDate != null) {
        final start = DateTime(
          _rangeStartDate!.year,
          _rangeStartDate!.month,
          _rangeStartDate!.day,
        );
        final rawEnd = _rangeEndDate ?? DateTime.now();
        final end = DateTime(
          rawEnd.year,
          rawEnd.month,
          rawEnd.day,
          23,
          59,
          59,
          999,
        );
        if (r.reportTime.isBefore(start) || r.reportTime.isAfter(end)) {
          return false;
        }
      }

      if (q.isEmpty) return true;
      return r.title.toLowerCase().contains(q) ||
          r.message.toLowerCase().contains(q) ||
          r.roomName.toLowerCase().contains(q) ||
          (r.customerName ?? '').toLowerCase().contains(q) ||
          (r.staffName ?? '').toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final provider = returnRoomReportsProvider(context: context);
    final reports = _filtered(provider.reportsMain);
    final isDesktop = screenWidth(context) >= mobileScreen;
    final canCreate = authorization(
      authorized: Authorizations().createRoomReport,
    );

    final innerScaffold = Scaffold(
      backgroundColor: Colors.white,
      appBar: appBar(
        context: context,
        title:
            widget.initialRoomName != null
                ? '${widget.initialRoomName} Reports'
                : 'Room Reports',
        backAction: () => Navigator.of(context).pop(),
        widget: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(10),
              onTap: () => provider.getReports(),
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.refresh_rounded, size: 19),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: Visibility(
        visible: canCreate,
        child: FloatingActionButtonMain(
          action: () async {
            final room =
                widget.initialRoomUuid != null
                    ? returnRoomsProvider().roomByUuid(widget.initialRoomUuid!)
                    : null;
            await showCreateOrEditRoomReportDialog(
              context: context,
              theme: theme,
              room: room,
            );
          },
          color: theme.lightModeColor.secColor100,
          text: 'Create Report',
          icon: Icons.report_outlined,
          theme: theme,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 20.0 : 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            GeneralTextfieldOnly(
              controller: _searchController,
              hint: 'Search by title, message, room, customer, or staff...',
              theme: theme,
              lines: 1,
              autoFocus: false,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 8,
                      children: [
                        ProductsFilterButton(
                          title: 'All',
                          number: 0,
                          currentSelected: _selectedFilter,
                          theme: theme,
                          action: () => setState(() => _selectedFilter = 0),
                        ),
                        ProductsFilterButton(
                          title: 'With Booking',
                          number: 1,
                          currentSelected: _selectedFilter,
                          theme: theme,
                          action: () => setState(() => _selectedFilter = 1),
                        ),
                        ProductsFilterButton(
                          title: 'Room Only',
                          number: 2,
                          currentSelected: _selectedFilter,
                          theme: theme,
                          action: () => setState(() => _selectedFilter = 2),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _openDatePicker(theme),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        spacing: 3,
                        children: [
                          if (screenWidth(context) > tabletScreenSmall)
                            Text(
                              _hasDateFilter ? 'Clear' : 'Set Date',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          DatePickerActionIcon(
                            isLoading: provider.isLoading,
                            hasDate: _hasDateFilter,
                            size: 20,
                            color: theme.lightModeColor.secColor100,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_hasDateFilter) ...[
              const SizedBox(height: 6),
              Text(
                _dateLabel(),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (provider.isLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: theme.lightModeColor.prColor300,
                ),
              ),
            Expanded(
              child:
                  reports.isEmpty
                      ? Center(
                        child: EmptyWidgetDisplayOnly(
                          title: 'No Room Reports',
                          subText:
                              'Room incident reports recorded by staff will appear here.',
                          height: 220,
                          theme: theme,
                        ),
                      )
                      : RefreshIndicator(
                        onRefresh: () => provider.getReports(),
                        color: theme.lightModeColor.prColor300,
                        backgroundColor: Colors.white,
                        child: ListView.builder(
                          padding: const EdgeInsets.only(top: 4, bottom: 100),
                          itemCount: reports.length,
                          itemBuilder: (ctx, index) {
                            final report = reports[index];
                            return _RoomReportTile(
                              report: report,
                              theme: theme,
                              onTap: () {
                                showRoomReportDetailDialog(
                                  context: context,
                                  theme: theme,
                                  report: report,
                                );
                              },
                            );
                          },
                        ),
                      ),
            ),
          ],
        ),
      ),
    );

    if (!isDesktop) {
      return innerScaffold;
    }

    final double sideSpacerWidth =
        screenWidth(context) < tabletScreenSmall
            ? 25
            : (screenWidth(context) > tabletScreenSmall &&
                screenWidth(context) < tabletScreen + 100)
            ? 50
            : 115;

    return Scaffold(
      body: Row(
        spacing: 15,
        children: [
          Container(width: sideSpacerWidth, color: Colors.transparent),
          Expanded(child: DesktopPageContainer(widget: innerScaffold)),
          Container(width: sideSpacerWidth, color: Colors.transparent),
        ],
      ),
    );
  }
}

class _RoomReportTile extends StatelessWidget {
  final RoomReport report;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const _RoomReportTile({
    required this.report,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent =
        report.hasBooking ? Colors.blue.shade700 : Colors.orange.shade800;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Ink(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(5),
          color: Colors.white,
        ),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        spacing: 6,
                        children: [
                          Icon(
                            Icons.report_problem_outlined,
                            size: 16,
                            color: accent,
                          ),
                          Flexible(
                            child: Text(
                              '${formatDateWithDay(report.reportTime)}  |  ${formatTime(report.reportTime)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              report.roomName,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: Colors.grey,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: const Color.fromARGB(162, 245, 245, 245),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        report.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        report.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          if (report.staffName?.trim().isNotEmpty == true)
                            Text(
                              'By: ${report.staffName!.trim()}',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (report.customerName?.trim().isNotEmpty == true)
                            Text(
                              'Guest: ${report.customerName!.trim()}',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.blue.shade800,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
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
