import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/sales/total_sales/total_sales_page.dart';
import 'package:stockall/providers/theme_provider.dart';

class SubStaffSalesSection extends StatelessWidget {
  final String subStaffUuid;
  const SubStaffSalesSection({
    super.key,
    required this.subStaffUuid,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final today = resolveBusinessDate(DateTime.now());
    final sevenDaysAgo = today.subtract(const Duration(days: 6));
    final windowStart = fourAm(sevenDaysAgo);
    final windowEnd = fourAmNextDay(today);

    final List<TempMainReceipt> allSales =
        returnReceiptProvider(context)
            .receipts
            .where((item) {
              if (item.subStaffUuid != subStaffUuid) return false;
              return !item.createdAt.isBefore(windowStart) &&
                  item.createdAt.isBefore(windowEnd);
            })
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final recentSales =
        allSales.length > 10 ? allSales.sublist(0, 10) : allSales;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(
        vertical: 25,
        horizontal: 10,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(
            color: Color.fromARGB(26, 0, 0, 0),
            blurRadius: 10,
          ),
        ],
        color: Colors.white,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  spacing: 5,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.grey.shade100,
                      ),
                      child: const Icon(
                        size: 16,
                        Icons.receipt_outlined,
                      ),
                    ),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                            'Total Sales'.toUpperCase(),
                          ),
                          Text(
                            'Recent 10 (Last 7 Days)',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) {
                          return TotalSalesPage(
                            subStaffId: subStaffUuid,
                          );
                        },
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    child: Row(
                      spacing: 5,
                      children: [
                        Text(
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                          ),
                          'See All',
                        ),
                        const Icon(
                          size: 14,
                          Icons.arrow_forward_ios_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Divider(color: Colors.grey.shade300, height: 25),
          if (recentSales.isEmpty)
            Center(
              child: EmptyWidgetDisplayOnly(
                title: 'Empty List',
                subText: 'No Sales found in the last 7 days.',
                theme: theme,
                height: 15,
                icon: Icons.clear,
              ),
            )
          else
            Column(
              spacing: 5,
              children:
                  recentSales
                      .map(
                        (item) => _SubStaffSaleRow(
                          receipt: item,
                          theme: theme,
                        ),
                      )
                      .toList(),
            ),
        ],
      ),
    );
  }
}

class _SubStaffSaleRow extends StatelessWidget {
  final TempMainReceipt receipt;
  final ThemeProvider theme;

  const _SubStaffSaleRow({
    required this.receipt,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) {
                return ReceiptPage(
                  isMain: false,
                  response: CheckoutResponse(
                    receipt: receipt,
                  ),
                );
              },
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 14,
            horizontal: 5,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.grey.shade400,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                        formatMoneyBig(
                          amount: receipt.getTotalRevenue(),
                          context: context,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    Flexible(
                      child: Text(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.normal,
                        ),
                        '${formatDateTime(receipt.createdAt)} - ${formatTime(receipt.createdAt)}',
                      ),
                    ),
                    const Icon(
                      size: 12,
                      Icons.arrow_forward_ios_rounded,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
