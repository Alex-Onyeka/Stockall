import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_day.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/components/service_record_badge.dart';
import 'package:stockall/pages/services/service_day/components/service_day_header.dart';
import 'package:stockall/pages/services/service_day/service_day_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// The day as a list: each attendant, then their bookings in order.
class ServiceDayMobile extends StatelessWidget {
  final ServiceDayView view;

  const ServiceDayMobile({super.key, required this.view});

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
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
                    : ListView(
                      padding: const EdgeInsets.fromLTRB(15, 5, 15, 30),
                      children: [
                        for (final column in view.columns)
                          _person(theme, column),
                      ],
                    ),
          ),
        ],
      ),
    );
  }

  Widget _person(ThemeProvider theme, ServiceDayColumn column) {
    return Padding(
      key: ValueKey('serviceDay-${column.key}'),
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Text(
                  column.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b1.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                serviceDayCountLabel(
                  column.bookings.length,
                  isActive: column.isActive,
                ),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final record in column.bookings) _booking(theme, record),
          if (column.bookings.isEmpty) Divider(color: Colors.grey.shade200),
        ],
      ),
    );
  }

  Widget _booking(ThemeProvider theme, ServiceRecord record) {
    final badge = serviceRecordBadge(record, now: view.now);
    final small = TextStyle(
      fontSize: theme.mobileTexts.b4.fontSize,
      color: Colors.grey.shade600,
    );
    final customer = record.customerName?.trim() ?? '';
    final end = record.effectiveEnd;
    return Padding(
      key: ValueKey('serviceDayBooking-${record.uuid}'),
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: Colors.grey.shade50,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () => view.onOpen(record),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: badge.color, width: 4)),
            ),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        end == null
                            ? '${formatTime(record.start)} · Open-ended'
                            : '${formatTime(record.start)} - ${formatTime(end)}',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${record.serviceName} · ${customer.isEmpty ? 'Walk-in Customer' : customer}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: small,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 3,
                  children: [
                    Text(
                      badge.label,
                      style: small.copyWith(
                        fontWeight: FontWeight.bold,
                        color: badge.color,
                      ),
                    ),
                    if (view.hasClash(record))
                      Text(
                        'Booked Twice',
                        style: small.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade700,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
