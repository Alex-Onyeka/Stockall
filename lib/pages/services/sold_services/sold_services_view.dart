import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/appointments/appointments_page.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/services/sold_services/sold_service_tile.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// The Sales page's Services view: one tile per sold service line in
// the Sales page's date window, payment chip and current department,
// with a status filter. Search is the Sales page's top Search, which
// opens Search For A Service. Its total is the value of the services
// sold, unpaid invoices included (under All): a breakdown of sales,
// never added to the Sales page or dashboard totals.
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
  late ({DateTime start, DateTime end}) window;

  ({DateTime start, DateTime end}) currentWindow() {
    final receipts = ReceiptsProvider();
    return salesWindow(
      dateSet: receipts.dateSet,
      rangeStartDate: receipts.rangeStartDate,
      rangeEndDate: receipts.rangeEndDate,
    );
  }

  // The Sales page's date changed: fetch that window's invoices too
  // (loadInvoices skips days it already has). The Invoices page's own
  // date filter is left as it is.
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

  void open(SoldServiceLine sold) {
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

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final receipts = returnReceiptProvider(context);
    final invoices = returnInvoicesProvider(context: context);
    // Status labels follow the services.
    returnServicesProvider(context: context);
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
                        '${soldServicesCount(shown)} billed'
                    : 'Services sold: '
                        '${formatMoneyMid(amount: total, context: context)} · '
                        '${soldServicesCount(shown)} sold',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            statusMenu(theme, all, statuses),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                widget.invoicesOnly
                    ? 'Value of unpaid & partially paid invoice services'
                    : 'Value of services sold',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
            appointmentsButton(theme),
          ],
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
                                  onTap: () => open(sold),
                                  onStatusChanged:
                                      (_) => setState(() {}),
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

  Widget appointmentsButton(ThemeProvider theme) {
    final color = theme.lightModeColor.prColor300;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('openAppointments'),
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(5),
        onTap:
            () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AppointmentsPage()),
            ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Icon(Icons.event_available_outlined, size: 16, color: color),
              Text(
                'Appointments',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // A compact "Status: All ▾" button that opens the status choices,
  // so the filter takes no row of its own on phones.
  Widget statusMenu(
    ThemeProvider theme,
    List<SoldServiceLine> all,
    List<String> statuses,
  ) {
    final style = TextStyle(fontSize: theme.mobileTexts.b3.fontSize);
    // All is '' here: a null value would close the menu as a cancel.
    return PopupMenuButton<String>(
      key: const ValueKey('soldServicesStatusMenu'),
      tooltip: 'Filter by status',
      initialValue: statusKey ?? '',
      onSelected:
          (key) => setState(() => statusKey = key.isEmpty ? null : key),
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
