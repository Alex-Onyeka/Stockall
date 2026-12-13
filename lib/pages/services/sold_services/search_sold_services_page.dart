import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/services/sold_services/sold_service_tile.dart';

// Search For A Service: the Sales page's top Search while the
// Services view is shown. Empty, it lists the service lines in the
// Sales page's date window and payment chip. With text, it lists
// the lines whose service or customer name matches, across every
// loaded receipt and invoice the Sales page may show (any date).
// One page for every width, as the Services view is.
class SearchSoldServicesPage extends StatefulWidget {
  final bool invoicesOnly;
  const SearchSoldServicesPage({super.key, this.invoicesOnly = false});

  @override
  State<SearchSoldServicesPage> createState() =>
      _SearchSoldServicesPageState();
}

class _SearchSoldServicesPageState extends State<SearchSoldServicesPage> {
  final TextEditingController searchController = TextEditingController();

  @override
  void dispose() {
    searchController.dispose();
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

  List<SoldServiceLine> lines(BuildContext context) {
    final receipts = returnReceiptProvider(context);
    final invoices = returnInvoicesProvider(context: context);
    returnServicesProvider(context: context);
    final query = searchController.text.trim();
    if (query.isEmpty) {
      if (widget.invoicesOnly) {
        return soldServiceLines(
          receipts: const [],
          invoices:
              invoices
                  .departmentInvoices()
                  .where((inv) => inv.getInvoiceStatus() != 2)
                  .toList(),
        );
      }
      return filterSoldServiceLinesByPayment(
        soldServiceLines(
          receipts: receipts.returnReceiptsBasedOnPaymentMethod(),
          invoices: const [],
        ),
        paymentMethod: receipts.paymentMethod,
        customMethod: receipts.selectedCustomPaymentMethod,
        allReceipts: receipts.receipts,
      );
    }
    return filterSoldServiceLines(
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
            receipts: receipts.departmentReceipts(),
            invoices: const [],
          ),
      search: query,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shown = lines(context);
    final isDesktop = screenWidth(context) >= mobileScreen;
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        appBar: appBar(context: context, title: 'Search For A Service'),
        body: Padding(
          padding: EdgeInsets.symmetric(horizontal: isDesktop ? 30 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              SizedBox(
                height: 38,
                child: TextField(
                  key: const ValueKey('soldServicesSearch'),
                  controller: searchController,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
                  decoration: InputDecoration(
                    hintText: 'Search service or customer',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon:
                        searchController.text.isEmpty
                            ? null
                            : IconButton(
                              key: const ValueKey('soldServicesSearchClear'),
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed:
                                  () => setState(searchController.clear),
                            ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child:
                    shown.isEmpty
                        ? EmptyWidgetDisplayOnly(
                          title: 'No Services Found',
                          subText:
                              searchController.text.trim().isEmpty
                                  ? 'No services were sold in this period'
                                  : 'No sold service matches this search',
                          icon: Icons.clear,
                          theme: theme,
                          height: 35,
                        )
                        : LayoutBuilder(
                          builder: (context, constraints) {
                            final columns =
                                isDesktop
                                    ? (constraints.maxWidth / 420)
                                        .floor()
                                        .clamp(1, 3)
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
          ),
        ),
      ),
    );
  }
}

// Opens Search For A Service full screen, as showSearchReceiptPage
// opens Search For A Receipt.
void showSearchSoldServicesPage(
  BuildContext context, {
  bool invoicesOnly = false,
}) {
  showGeneralDialog(
    context: context,
    pageBuilder:
        (pageContext, animation, secondaryAnimation) =>
            SearchSoldServicesPage(invoicesOnly: invoicesOnly),
  );
}
