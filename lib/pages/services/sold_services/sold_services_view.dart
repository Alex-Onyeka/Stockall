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
                (ServiceRecordListTab.ready, 'Ready for Pickup'),
                (ServiceRecordListTab.overdue, 'Overdue'),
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
                                child: ServiceRecordTile(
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

class ServiceRecordTile extends StatelessWidget {
  final ServiceRecord record;
  final ServiceRecordMoney money;
  // Another booking takes the same time.
  final bool hasClash;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const ServiceRecordTile({
    super.key,
    required this.record,
    required this.money,
    required this.hasClash,
    required this.theme,
    required this.onTap,
  });

  Widget _pill({
    required String label,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.30),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (icon != null)
            Icon(icon, size: 11, color: color),
          Text(
            label,
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (label: stateLabel, color: stateColor) =
        serviceRecordBadge(record);
    final customStatus =
        record.serviceStatus != null
            ? serviceStatusDefinition(
              record.serviceStatus!,
              record.serviceUuid,
            )
            : null;
    final dateFmt = DateFormat('d MMM, h:mm a');
    final primary = theme.lightModeColor.prColor300;
    final customerName =
        record.customerName?.isNotEmpty == true
            ? record.customerName!
            : 'Walk-in Customer';
    final scheduleText =
        record.effectiveEnd != null
            ? '${dateFmt.format(record.start)} – ${dateFmt.format(record.effectiveEnd!)}'
            : '${dateFmt.format(record.start)} · Open-ended';

    final bool isPaid = money.isFullyPaid;
    final bool isPartPaid = !isPaid && money.paid > 0.01;
    final String paymentLabel =
        isPaid
            ? 'Paid'
            : isPartPaid
            ? 'Part Paid'
            : 'Unpaid';
    final Color paymentColor =
        isPaid
            ? Colors.green.shade700
            : isPartPaid
            ? Colors.orange.shade700
            : Colors.red.shade600;
    final String balanceText =
        isPaid
            ? 'Paid in full'
            : 'Due: ${formatMoneyMid(amount: money.owed, context: context)}';

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: stateColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      bottomLeft: Radius.circular(12),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      12,
                      11,
                      12,
                      11,
                    ),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment:
                              CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                borderRadius:
                                    BorderRadius.circular(
                                      10,
                                    ),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end:
                                      Alignment.bottomRight,
                                  colors: [
                                    stateColor.withValues(
                                      alpha: 0.15,
                                    ),
                                    stateColor.withValues(
                                      alpha: 0.05,
                                    ),
                                  ],
                                ),
                                border: Border.all(
                                  color: stateColor
                                      .withValues(
                                        alpha: 0.22,
                                      ),
                                ),
                              ),
                              child: Icon(
                                Icons
                                    .design_services_rounded,
                                size: 20,
                                color: stateColor,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,
                                children: [
                                  Text(
                                    record.serviceName,
                                    maxLines: 1,
                                    overflow:
                                        TextOverflow
                                            .ellipsis,
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b2
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons
                                            .person_outline_rounded,
                                        size: 13,
                                        color:
                                            Colors
                                                .grey
                                                .shade600,
                                      ),
                                      const SizedBox(
                                        width: 4,
                                      ),
                                      Expanded(
                                        child: Text(
                                          customerName,
                                          maxLines: 1,
                                          overflow:
                                              TextOverflow
                                                  .ellipsis,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b4
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .w600,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _pill(
                              label: stateLabel,
                              color: stateColor,
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: Colors.grey.shade400,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 13,
                              color:
                                  theme
                                      .lightModeColor
                                      .secColor200,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                scheduleText,
                                maxLines: 1,
                                overflow:
                                    TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.w500,
                                  color:
                                      theme
                                          .lightModeColor
                                          .secColor200,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (record.attendantLabel != null ||
                            (record.tagNumber?.trim().isNotEmpty ??
                                false) ||
                            record.extraServices.isNotEmpty ||
                            customStatus != null ||
                            hasClash) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment:
                                WrapCrossAlignment.center,
                            children: [
                              if (record.tagNumber
                                      ?.trim()
                                      .isNotEmpty ==
                                  true)
                                _pill(
                                  label:
                                      'Tag: ${record.tagNumber!.trim()}',
                                  color: Colors.indigo.shade700,
                                  icon:
                                      Icons
                                          .confirmation_number_outlined,
                                ),
                              if (record.extraServices.isNotEmpty)
                                _pill(
                                  label:
                                      '+${record.extraServices.length} more',
                                  color: primary,
                                  icon: Icons.layers_outlined,
                                ),
                              if (record.attendantLabel !=
                                  null)
                                Row(
                                  mainAxisSize:
                                      MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.badge_outlined,
                                      size: 13,
                                      color:
                                          Colors
                                              .grey
                                              .shade600,
                                    ),
                                    const SizedBox(
                                      width: 4,
                                    ),
                                    Text(
                                      record
                                          .attendantLabel!,
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b4
                                                .fontSize,
                                        color:
                                            Colors
                                                .grey
                                                .shade700,
                                        fontWeight:
                                            FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              if (customStatus != null)
                                _pill(
                                  label: customStatus.label,
                                  color: customStatus.color,
                                ),
                              if (hasClash)
                                _pill(
                                  label: 'Booked Twice',
                                  color:
                                      Colors.red.shade700,
                                  icon:
                                      Icons
                                          .warning_amber_rounded,
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 9),
                        Divider(
                          height: 1,
                          thickness: 0.7,
                          color: Colors.grey.shade200,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment
                                  .spaceBetween,
                          children: [
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: formatMoneyMid(
                                        amount: money.total,
                                        context: context,
                                      ),
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b3
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.bold,
                                        color: primary,
                                      ),
                                    ),
                                    TextSpan(
                                      text:
                                          '  •  $balanceText',
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b4
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.w500,
                                        color:
                                            Colors
                                                .grey
                                                .shade700,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow:
                                    TextOverflow.ellipsis,
                              ),
                            ),
                            if (!record.isCalledOff) ...[
                              const SizedBox(width: 8),
                              _pill(
                                label: paymentLabel,
                                color: paymentColor,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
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
