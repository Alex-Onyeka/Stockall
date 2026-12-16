import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/services/components/service_record_badge.dart';
import 'package:stockall/pages/services/service_day/service_day_page.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/pages/services/sold_services/sold_service_tile.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// The Sales page's Service Records view: displays Hotel-style ServiceRecords
// (with All / Active / Scheduled / Past / Unpaid tabs, status filter, and
// tap-to-open ServiceRecordDetailsPage) as well as any legacy sold service
// lines on receipts/invoices so historical data remains visible.
class SoldServicesView extends StatefulWidget {
  final ThemeProvider theme;
  final bool isDesktop;
  final bool invoicesOnly;

  const SoldServicesView({
    super.key,
    required this.theme,
    this.isDesktop = false,
    this.invoicesOnly = false,
  });

  @override
  State<SoldServicesView> createState() => _SoldServicesViewState();
}

class _SoldServicesViewState extends State<SoldServicesView> {
  String? statusKey;
  ServiceRecordListTab selectedTab = ServiceRecordListTab.all;
  late ({DateTime start, DateTime end}) window;

  ({DateTime start, DateTime end}) currentWindow() {
    final receipts = ReceiptsProvider();
    return salesWindow(
      dateSet: receipts.dateSet,
      rangeStartDate: receipts.rangeStartDate,
      rangeEndDate: receipts.rangeEndDate,
    );
  }

  void onSalesChanged() {
    final next = currentWindow();
    if (next == window) return;
    window = next;
    final receipts = ReceiptsProvider();
    final start =
        receipts.rangeStartDate ??
        receipts.dateSet ??
        resolveBusinessDate(DateTime.now());
    final end = receipts.rangeEndDate ?? receipts.dateSet ?? start;
    InvoicesProvider().loadInvoices(
      shopId(),
      startDate: start,
      endDate: end,
    );
  }

  @override
  void initState() {
    super.initState();
    window = currentWindow();
    ReceiptsProvider().addListener(onSalesChanged);
  }

  @override
  void dispose() {
    ReceiptsProvider().removeListener(onSalesChanged);
    super.dispose();
  }

  void openLegacy(SoldServiceLine sold) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => ReceiptPage(
              response:
                  sold.isInvoice
                      ? CheckoutResponse(invoice: sold.invoice)
                      : CheckoutResponse(receipt: sold.receipt),
              isMain: false,
            ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void openRecord(ServiceRecord record) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceRecordDetailsPage(recordUuid: record.uuid),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final receipts = returnReceiptProvider(context);
    final invoices = returnInvoicesProvider(context: context);
    final recordsProvider = returnServiceRecordsProvider(context: context);
    returnServicesProvider(context: context);

    // On Invoices List page, keep legacy invoice service lines view.
    if (widget.invoicesOnly) {
      return _buildLegacySoldLinesView(
        context: context,
        theme: theme,
        receipts: receipts,
        invoices: invoices,
      );
    }

    final allRecords = recordsProvider.records();
    final legacyLines = soldServiceLines(
      receipts: receipts.returnReceiptsBasedOnPaymentMethod(),
      invoices: const [],
    );

    // If there are no new ServiceRecords yet and there are legacy sold lines,
    // show legacy lines seamlessly while still supporting new records once created.
    if (allRecords.isEmpty && legacyLines.isNotEmpty) {
      return _buildLegacySoldLinesView(
        context: context,
        theme: theme,
        receipts: receipts,
        invoices: invoices,
      );
    }

    // Services sold without a booking stay listed beside the bookings. Those
    // added to a booking are already in its total.
    final soldLines = filterSoldServiceLinesByPayment(
      legacyLines
          .where((sold) => sold.receipt?.serviceRecordUuid == null)
          .toList(),
      paymentMethod: receipts.paymentMethod,
      customMethod: receipts.selectedCustomPaymentMethod,
      allReceipts: receipts.receipts,
    );

    final recordStatuses =
        {
          for (final r in allRecords)
            if (r.serviceStatus?.isNotEmpty == true) r.serviceStatus!,
          ...soldServiceStatuses(soldLines),
        }.toList();
    if (statusKey != null && !recordStatuses.contains(statusKey)) {
      statusKey = null;
    }

    final shownRecords = filterServiceRecords(
      records: allRecords,
      tab: selectedTab,
      statusKey: statusKey,
      window: currentWindow(),
    );
    final shownSold =
        selectedTab == ServiceRecordListTab.all ||
                selectedTab == ServiceRecordListTab.past
            ? filterSoldServiceLines(soldLines, statusKey: statusKey)
            : const <SoldServiceLine>[];

    final totalValue = shownRecords.fold<double>(
      soldServicesTotal(shownSold),
      (sum, r) => sum + recordsProvider.moneyOf(r).total,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                key: const ValueKey('soldServicesTotal'),
                'Service records: '
                '${formatMoneyMid(amount: totalValue, context: context)} · '
                '${shownRecords.length} record${shownRecords.length == 1 ? '' : 's'}'
                '${shownSold.isEmpty ? '' : ' · ${shownSold.length} sold'}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Day View',
              visualDensity: VisualDensity.compact,
              onPressed: () => openServiceDayPage(context),
              icon: Icon(
                Icons.calendar_view_day_outlined,
                size: 20,
                color: theme.lightModeColor.prColor300,
              ),
            ),
            if (recordStatuses.isNotEmpty)
              _recordStatusMenu(theme, allRecords, soldLines, recordStatuses),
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
                (ServiceRecordListTab.upcoming, 'Scheduled'),
                (ServiceRecordListTab.past, 'Past'),
                (ServiceRecordListTab.unpaid, 'Unpaid'),
              ])
                ChoiceChip(
                  label: Text(
                    entry.$2,
                    style: TextStyle(fontSize: theme.mobileTexts.b4.fontSize),
                  ),
                  selected: selectedTab == entry.$1,
                  onSelected: (_) => setState(() => selectedTab = entry.$1),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child:
              shownRecords.isEmpty && shownSold.isEmpty
                  ? EmptyWidgetDisplayOnly(
                    title: 'No Service Records',
                    subText:
                        allRecords.isEmpty
                            ? 'Book or record a service from its details page or the Cart Services tab'
                            : 'No service records match these dates and this filter',
                    icon: Icons.design_services_outlined,
                    theme: theme,
                    height: 35,
                  )
                  : LayoutBuilder(
                    builder: (context, constraints) {
                      final columns =
                          widget.isDesktop
                              ? (constraints.maxWidth / 420).floor().clamp(
                                1,
                                3,
                              )
                              : 1;
                      final width =
                          (constraints.maxWidth - (columns - 1) * 12) /
                          columns;
                      return SingleChildScrollView(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            for (final rec in shownRecords)
                              SizedBox(
                                width: width,
                                child: _ServiceRecordTile(
                                  key: ValueKey('serviceRecord-${rec.uuid}'),
                                  record: rec,
                                  money: recordsProvider.moneyOf(rec),
                                  hasClash:
                                      recordsProvider
                                          .clashesOf(rec)
                                          .isNotEmpty,
                                  theme: theme,
                                  onTap: () => openRecord(rec),
                                ),
                              ),
                            if (shownSold.isNotEmpty)
                              SizedBox(
                                width: constraints.maxWidth,
                                child: Text(
                                  'Sold Without a Booking',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b3.fontSize,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            for (final sold in shownSold)
                              SizedBox(
                                width: width,
                                child: SoldServiceTile(
                                  key: ValueKey(
                                    'soldService-${sold.line.uuid}',
                                  ),
                                  sold: sold,
                                  theme: theme,
                                  onTap: () => openLegacy(sold),
                                  onStatusChanged: (_) => setState(() {}),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }

  Widget _recordStatusMenu(
    ThemeProvider theme,
    List<ServiceRecord> all,
    List<SoldServiceLine> sold,
    List<String> statuses,
  ) {
    final style = TextStyle(fontSize: theme.mobileTexts.b3.fontSize);
    String labelFor(String key) {
      final record = all.where((r) => r.serviceStatus == key).firstOrNull;
      return record == null
          ? statusLabel(key, sold)
          : serviceStatusDefinition(key, record.serviceUuid).label;
    }

    return PopupMenuButton<String>(
      key: const ValueKey('soldServicesStatusMenu'),
      tooltip: 'Filter by status',
      initialValue: statusKey ?? '',
      onSelected: (key) => setState(() => statusKey = key.isEmpty ? null : key),
      itemBuilder:
          (_) => [
            PopupMenuItem<String>(
              key: const ValueKey('soldServicesStatusAll'),
              value: '',
              child: Text('All', style: style),
            ),
            for (final key in statuses)
              PopupMenuItem<String>(
                key: ValueKey('soldServicesStatus-$key'),
                value: key,
                child: Text(labelFor(key), style: style),
              ),
          ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Status: ${statusKey == null ? 'All' : labelFor(statusKey!)}',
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

  Widget _buildLegacySoldLinesView({
    required BuildContext context,
    required ThemeProvider theme,
    required ReceiptsProvider receipts,
    required InvoicesProvider invoices,
  }) {
    final all =
        widget.invoicesOnly
            ? soldServiceLines(
              receipts: const [],
              invoices:
                  invoices
                      .departmentInvoices()
                      .where((inv) => inv.getInvoiceStatus() != 2)
                      .toList(),
            )
            : soldServiceLines(
              receipts: receipts.returnReceiptsBasedOnPaymentMethod(),
              invoices: const [],
            );
    final statuses = soldServiceStatuses(all);
    if (statusKey != null && !statuses.contains(statusKey)) {
      statusKey = null;
    }
    final shown = filterSoldServiceLines(
      widget.invoicesOnly
          ? all
          : filterSoldServiceLinesByPayment(
            all,
            paymentMethod: receipts.paymentMethod,
            customMethod: receipts.selectedCustomPaymentMethod,
            allReceipts: receipts.receipts,
          ),
      statusKey: statusKey,
    );
    final total = soldServicesTotal(shown);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                key: const ValueKey('soldServicesTotal'),
                widget.invoicesOnly
                    ? 'Invoice services: '
                        '${formatMoneyMid(amount: total, context: context)} · '
                        '${shown.length} billed'
                    : 'Services sold: '
                        '${formatMoneyMid(amount: total, context: context)} · '
                        '${shown.length} sold',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            statusMenu(theme, all, statuses),
          ],
        ),
        Text(
          widget.invoicesOnly
              ? 'Value of unpaid & partially paid invoice services'
              : 'Value of services sold',
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child:
              shown.isEmpty
                  ? EmptyWidgetDisplayOnly(
                    title: 'No Services Sold',
                    subText:
                        all.isEmpty
                            ? 'No services were sold in this period'
                            : 'No sold services match this filter',
                    icon: Icons.clear,
                    theme: theme,
                    height: 35,
                  )
                  : LayoutBuilder(
                    builder: (context, constraints) {
                      final columns =
                          widget.isDesktop
                              ? (constraints.maxWidth / 420).floor().clamp(
                                1,
                                3,
                              )
                              : 1;
                      final width =
                          (constraints.maxWidth - (columns - 1) * 12) /
                          columns;
                      return SingleChildScrollView(
                        child: Wrap(
                          spacing: 12,
                          children: [
                            for (final sold in shown)
                              SizedBox(
                                width: width,
                                child: SoldServiceTile(
                                  key: ValueKey(
                                    'soldService-${sold.line.uuid}',
                                  ),
                                  sold: sold,
                                  theme: theme,
                                  onTap: () => openLegacy(sold),
                                  onStatusChanged: (_) => setState(() {}),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }

  Widget statusMenu(
    ThemeProvider theme,
    List<SoldServiceLine> all,
    List<String> statuses,
  ) {
    final style = TextStyle(fontSize: theme.mobileTexts.b3.fontSize);
    return PopupMenuButton<String>(
      key: const ValueKey('soldServicesStatusMenu'),
      tooltip: 'Filter by status',
      initialValue: statusKey ?? '',
      onSelected: (key) => setState(() => statusKey = key.isEmpty ? null : key),
      itemBuilder:
          (_) => [
            PopupMenuItem<String>(
              key: const ValueKey('soldServicesStatusAll'),
              value: '',
              child: Text('All', style: style),
            ),
            for (final key in statuses)
              PopupMenuItem<String>(
                key: ValueKey('soldServicesStatus-$key'),
                value: key,
                child: Text(statusLabel(key, all), style: style),
              ),
          ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Status: '
              '${statusKey == null ? 'All' : statusLabel(statusKey!, all)}',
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

  String statusLabel(String key, List<SoldServiceLine> lines) {
    final serviceUuid =
        lines.firstWhere((sold) => sold.status == key).line.serviceUuid;
    return serviceStatusDefinition(key, serviceUuid).label;
  }
}

class _ServiceRecordTile extends StatelessWidget {
  final ServiceRecord record;
  final ServiceRecordMoney money;
  // Another booking takes the same time.
  final bool hasClash;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const _ServiceRecordTile({
    super.key,
    required this.record,
    required this.money,
    required this.hasClash,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (label: stateLabel, color: stateColor) = serviceRecordBadge(record);
    final customStatus =
        record.serviceStatus != null
            ? serviceStatusDefinition(record.serviceStatus!, record.serviceUuid)
            : null;
    final dateFmt = DateFormat('d MMM, h:mm a');

    return Card(
      elevation: 0,
      color: Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      record.serviceName,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    formatMoneyMid(amount: money.total, context: context),
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b2.fontSize,
                      fontWeight: FontWeight.bold,
                      color: theme.lightModeColor.prColor300,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      record.customerName?.isNotEmpty == true
                          ? record.customerName!
                          : 'Walk-in Customer',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                  Text(
                    money.isFullyPaid
                        ? 'Paid'
                        : 'Due: ${formatMoneyMid(amount: money.owed, context: context)}',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.w600,
                      color:
                          money.isFullyPaid
                              ? Colors.green.shade700
                              : Colors.red.shade700,
                    ),
                  ),
                ],
              ),
              if (record.attendantLabel != null || hasClash)
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        record.attendantLabel == null
                            ? ''
                            : 'Attendant: ${record.attendantLabel}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    if (hasClash)
                      Text(
                        'Booked Twice',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade700,
                        ),
                      ),
                  ],
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      record.effectiveEnd != null
                          ? '${dateFmt.format(record.start)} – ${dateFmt.format(record.effectiveEnd!)}'
                          : '${dateFmt.format(record.start)} · Open-ended',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: stateColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      stateLabel,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        fontWeight: FontWeight.w600,
                        color: stateColor,
                      ),
                    ),
                  ),
                  if (customStatus != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: customStatus.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        customStatus.label,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.w600,
                          color: customStatus.color,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
