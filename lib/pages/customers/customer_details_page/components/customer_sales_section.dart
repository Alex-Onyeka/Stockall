import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/sales/total_sales/total_sales_page.dart';
import 'package:stockall/providers/theme_provider.dart';

class CustomerSalesSection extends StatelessWidget {
  final String customerUuid;
  final DateTime? startDate;
  final DateTime? endDate;
  const CustomerSalesSection({
    super.key,
    required this.customerUuid,
    this.startDate,
    this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    final hasRange = startDate != null && endDate != null;
    final customersByDept =
        returnShopProvider(context: context).userShop()?.customersByDepartment ==
        true;
    final today = resolveBusinessDate(DateTime.now());
    final rawSales =
        hasRange
            ? returnReceiptProvider(context).receipts.where(
              (item) =>
                  item.customerUuid == customerUuid &&
                  !item.createdAt.isBefore(
                    fourAm(startDate!),
                  ) &&
                  !item.createdAt.isAfter(
                    fourAmNextDay(endDate!),
                  ),
            ).toList()
            : !customersByDept
            ? returnReceiptProvider(context).receipts.where(
              (item) =>
                  item.customerUuid == customerUuid &&
                  !item.createdAt.isBefore(fourAm(today)) &&
                  item.createdAt.isBefore(fourAmNextDay(today)),
            ).toList()
            : returnReceiptProvider(context)
                .returnOwnReceiptsByDayOrWeek()
                .where(
                  (item) =>
                      item.customerUuid == customerUuid,
                )
                .toList();
    List<TempMainReceipt> sales =
        rawSales.length > 5
            ? rawSales.sublist(0, 4)
            : rawSales;

    return Container(
      margin: EdgeInsets.only(top: 10),
      padding: EdgeInsets.symmetric(
        vertical: 25,
        horizontal: 10,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: [
          BoxShadow(
            color: const Color.fromARGB(26, 0, 0, 0),
            blurRadius: 10,
          ),
        ],
        color: Colors.white,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: 5,
                children: [
                  Container(
                    padding: EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey.shade100,
                    ),
                    child: Icon(
                      size: 16,
                      Icons.receipt_outlined,
                    ),
                  ),
                  Text(
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                    (hasRange ? 'Sales' : 'Today\'s Sales')
                        .toUpperCase(),
                  ),
                ],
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
                            customerUuid: customerUuid,
                          );
                        },
                      ),
                    );
                  },
                  child: Padding(
                    padding: EdgeInsetsGeometry.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    child: Row(
                      spacing: 5,
                      children: [
                        Text(
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                          ),
                          'View All',
                        ),
                        Icon(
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
          Builder(
            builder: (context) {
              if (sales.isEmpty) {
                return Center(
                  child: EmptyWidgetDisplayOnly(
                    title: 'Empty List',
                    subText: 'No Sales Found for Today',
                    theme: theme,
                    height: 15,
                    icon: Icons.clear,
                  ),
                );
              } else {
                return Column(
                  spacing: 5,
                  children:
                      sales
                          .map(
                            (item) => CustomerSalesList(
                              receipt: item,
                              theme: theme,
                            ),
                          )
                          .toList(),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

class CustomerSalesList extends StatelessWidget {
  final TempMainReceipt receipt;
  const CustomerSalesList({
    super.key,
    required this.theme,
    required this.receipt,
  });

  final ThemeProvider theme;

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
          padding: EdgeInsets.symmetric(
            vertical: 14,
            horizontal: 5,
          ),
          decoration: BoxDecoration(),
          child: Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Container(
                      padding: EdgeInsets.all(4),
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
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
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
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.normal,
                        ),
                        "${formatDateTime(receipt.createdAt)} - ${formatTime(receipt.createdAt)}",
                      ),
                    ),
                    Icon(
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
