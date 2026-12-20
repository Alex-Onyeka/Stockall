import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_day.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/components/service_record_badge.dart';
import 'package:stockall/pages/services/service_day/components/service_day_header.dart';
import 'package:stockall/pages/services/service_day/service_day_page.dart';
import 'package:stockall/providers/theme_provider.dart';

const double _hourHeight = 72;
const double _hoursWidth = 64;
const double _minColumn = 170;

// The day as a timetable: a column for each attendant against the hours.
class ServiceDayDesktop extends StatefulWidget {
  final ServiceDayView view;

  const ServiceDayDesktop({super.key, required this.view});

  @override
  State<ServiceDayDesktop> createState() => _ServiceDayDesktopState();
}

class _ServiceDayDesktopState extends State<ServiceDayDesktop> {
  // The names and the timetable scroll sideways together.
  final _names = ScrollController();
  final _grid = ScrollController();

  @override
  void initState() {
    super.initState();
    _names.addListener(() => _follow(_names, _grid));
    _grid.addListener(() => _follow(_grid, _names));
  }

  void _follow(ScrollController from, ScrollController to) {
    if (to.hasClients && to.offset != from.offset) to.jumpTo(from.offset);
  }

  @override
  void dispose() {
    _names.dispose();
    _grid.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final view = widget.view;
    return DesktopCenterContainer(
      width: 1300,
      mainWidget: Scaffold(
        backgroundColor: Colors.white,
        appBar: appBar(
          context: context,
          title: 'Day View',
          backAction: () => Navigator.of(context).pop(),
          widget: IconButton(
            tooltip: 'Refresh',
            onPressed: view.isRefreshing ? null : view.onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ServiceDayHeader(view: view),
            Expanded(
              child:
                  view.columns.isEmpty
                      ? EmptyWidgetDisplayOnly(
                        title: 'No Bookings',
                        subText: 'Bookings for this day show here.',
                        icon: Icons.event_available_outlined,
                        theme: theme,
                        height: 35,
                      )
                      : LayoutBuilder(
                        builder:
                            (context, constraints) =>
                                _timetable(theme, constraints.maxWidth),
                      ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timetable(ThemeProvider theme, double width) {
    final view = widget.view;
    final blocks = [
      for (final column in view.columns)
        serviceDayBlocks(column.bookings, view.day, now: view.now),
    ];
    final nowMinute =
        view.isToday ? view.now.hour * 60 + view.now.minute : null;
    final hours = serviceDayHours(
      blocks.expand((b) => b),
      nowMinute: nowMinute,
    );
    final columnWidth = math.max(
      _minColumn,
      (width - _hoursWidth) / view.columns.length,
    );
    final height = (hours.to - hours.from) * _hourHeight;
    final lines = Colors.grey.shade200;

    return Column(
      children: [
        Row(
          children: [
            const SizedBox(width: _hoursWidth),
            Expanded(
              child: Scrollbar(
                controller: _names,
                child: SingleChildScrollView(
                  controller: _names,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final column in view.columns)
                        SizedBox(
                          width: columnWidth,
                          child: _name(theme, column),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        Divider(height: 1, color: lines),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _hoursWidth,
                  height: height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var h = hours.from; h < hours.to; h++)
                        Positioned(
                          top: (h - hours.from) * _hourHeight - 7,
                          right: 8,
                          child: Text(
                            '${h % 12 == 0 ? 12 : h % 12} ${h < 12 ? 'AM' : 'PM'}',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _grid,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: columnWidth * view.columns.length,
                      height: height,
                      child: Stack(
                        children: [
                          for (var h = hours.from; h <= hours.to; h++)
                            Positioned(
                              top: (h - hours.from) * _hourHeight,
                              left: 0,
                              right: 0,
                              child: Container(height: 1, color: lines),
                            ),
                          for (var c = 0; c < blocks.length; c++) ...[
                            Positioned(
                              top: 0,
                              bottom: 0,
                              left: c * columnWidth,
                              child: Container(width: 1, color: lines),
                            ),
                            for (final block in blocks[c])
                              _block(
                                theme,
                                block,
                                left: c * columnWidth,
                                width: columnWidth,
                                fromHour: hours.from,
                              ),
                          ],
                          if (nowMinute != null)
                            Positioned(
                              key: const ValueKey('serviceDayNow'),
                              top:
                                  (nowMinute / 60 - hours.from) * _hourHeight,
                              left: 0,
                              right: 0,
                              child: IgnorePointer(
                                child: Container(
                                  height: 2,
                                  color: Colors.red.shade400,
                                ),
                              ),
                            ),
                        ],
                      ),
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

  Widget _name(ThemeProvider theme, ServiceDayColumn column) {
    return Padding(
      key: ValueKey('serviceDay-${column.key}'),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            column.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            serviceDayCountLabel(
              column.bookings.length,
              isActive: column.isActive,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _block(
    ThemeProvider theme,
    ServiceDayBlock block, {
    required double left,
    required double width,
    required int fromHour,
  }) {
    final view = widget.view;
    final record = block.record;
    final badge = serviceRecordBadge(record, now: view.now);
    final hasClash = view.hasClash(record);
    final customer = record.customerName?.trim() ?? '';
    final who = customer.isEmpty ? 'Walk-in Customer' : customer;
    final end = record.effectiveEnd;
    final time =
        end == null
            ? '${formatTime(record.start)} · Open-ended'
            : '${formatTime(record.start)} - ${formatTime(end)}';
    final gap = record.bufferMinutes ?? 0;
    final laneWidth = (width - 6) / block.lanes;
    final text = TextStyle(
      fontSize: theme.mobileTexts.b4.fontSize,
      color: Colors.grey.shade800,
    );
    Widget line(String value, TextStyle style) => Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );

    return Positioned(
      key: ValueKey('serviceDayBooking-${record.uuid}'),
      top: (block.startMinute / 60 - fromHour) * _hourHeight + 1,
      left: left + 4 + block.lane * laneWidth,
      width: laneWidth - 2,
      height: (block.endMinute - block.startMinute) / 60 * _hourHeight - 2,
      child: Tooltip(
        message: [
          time,
          '${record.serviceName} · $who',
          badge.label,
          if (gap > 0) '${serviceDurationLabel(gap)} gap after',
          if (hasClash) 'Booked Twice',
        ].join('\n'),
        child: Material(
          color: Color.alphaBlend(
            badge.color.withValues(alpha: 0.12),
            Colors.white,
          ),
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(5),
          child: InkWell(
            onTap: () => view.onOpen(record),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: hasClash ? Colors.red.shade700 : badge.color,
                    width: 3,
                  ),
                ),
              ),
              // A short booking shows its first lines; the rest is clipped.
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    line(
                      '${record.serviceName} · $who',
                      text.copyWith(fontWeight: FontWeight.bold),
                    ),
                    line(time, text),
                    line(
                      hasClash ? '${badge.label} · Booked Twice' : badge.label,
                      text.copyWith(
                        fontWeight: FontWeight.bold,
                        color: hasClash ? Colors.red.shade700 : badge.color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
