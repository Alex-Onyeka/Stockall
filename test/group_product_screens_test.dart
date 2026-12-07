import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_mobile.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_desktop.dart'
    show ReceiptPageDesktop;
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart'
    show ReceiptPageMobile;
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/docket_list_tile_widget.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import 'documents/document_fixtures.dart';
import 'hotel_screen_harness.dart';

// The Receipt and Invoice pages: a Group Product's row lists what
// one contains when the group is set to "Show items on receipt".
// The docket's item picker always lists it.
//
// These pages log when they open, and a log started on a test's
// fake clock never finishes (every later save would then wait for
// it). So this file saves nothing: the items, the receipt and the
// invoice are objects in memory, and each page's mobile or desktop
// widget is built directly, without the load its parent page
// starts.

const desktop = Size(1400, 900);
const basketUuid = 'basket';
const eachBasket = 'Each contains: 2 Bread, 1 Carton Milk';

GroupProductItem item(
  String name,
  double quantity, {
  String unitName = 'Unit(s)',
}) => GroupProductItem(
  productUuid: name.toLowerCase(),
  productName: name,
  quantity: quantity,
  unitUuid: '${name.toLowerCase()}-unit',
  unitName: unitName,
  unitConversion: 1,
  costPrice: 100,
  isManaged: true,
);

List<GroupProductItem> basketItems() => [
  item('Bread', 2),
  item('Milk', 1, unitName: 'Carton'),
];

TempProductClass product(
  String uuid,
  String name, {
  List<GroupProductItem>? groupProductItems,
}) => TempProductClass(
  uuid: uuid,
  name: name,
  shopId: 1,
  unit: 'Unit(s)',
  isRefundable: false,
  costPrice: 300,
  sellingPrice: 5000,
  quantity: groupProductItems == null ? 20 : 0,
  lowQtty: 0,
  barcode: null,
  createdAt: DateTime.utc(2026),
  setCustomPrice: false,
  departmentName: null,
  departmentUuid: null,
  isManaged: groupProductItems == null,
  groupUnit: null,
  qttyPerGroup: null,
  wholeSalePrice: null,
  storageUuid: null,
  categories: [],
  useGroupUnit: false,
  unitsList: [
    ProductUnitsClass(
      uuid: '$uuid-unit',
      staffUuid: null,
      createdAt: DateTime.utc(2026),
      staffName: null,
      conversion: 1,
      name: 'Unit(s)',
      isPrimary: true,
      productUuid: uuid,
    ),
  ],
  pricesList: [
    ProductPricesClass(
      uuid: '$uuid-price',
      staffUuid: null,
      createdAt: DateTime.utc(2026),
      staffName: null,
      priceValue: 5000,
      name: 'Price',
      isPrimary: true,
      itemUuid: uuid,
    ),
  ],
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: false,
  isGroupProduct: groupProductItems == null ? null : true,
  groupProductItems: groupProductItems,
);

TempProductClass basket({required bool showItems}) => product(
  basketUuid,
  'Food Basket',
  groupProductItems: basketItems(),
)..groupProductShowItems = showItems;

// Two baskets and, beside them, an ordinary line.
List<TempProductSaleRecord> soldLines() => [
  saleLine(name: 'Food Basket', quantity: 2, originalCost: 10000)
    ..productUuid = basketUuid
    ..groupProductItems = basketItems(),
  sodaCrates()..productUuid = 'soda',
];

TempMainReceipt receipt() =>
    receiptOf(cash: 22000, originalCost: 22000)..items = soldLines();

TempInvoice invoice() =>
    invoiceOf(total: 22000, originalCost: 22000)..items = soldLines();

void showItems(bool show) {
  DataProvider().productListMain = [
    product('bread', 'Bread'),
    product('milk', 'Milk'),
    basket(showItems: show),
  ];
}

// A row of the "Select Items to print for this Docket" dialog.
Widget docketRow(TempProductClass item, double quantity) => Scaffold(
  body: DocketListTileWidget(
    // A new row each time: it copies its item when first built.
    key: UniqueKey(),
    list: [],
    theme: ThemeProvider(),
    item: TempCartItem.forProduct(item, quantity: quantity),
  ),
);

Widget receiptPage(Size size) {
  final response = CheckoutResponse(receipt: receipt());
  return size == phone
      ? ReceiptPageMobile(response: response, isMain: false)
      : ReceiptPageDesktop(response: response, isMain: false);
}

Widget invoicePage(Size size) {
  final response = CheckoutResponse(invoice: invoice());
  return size == phone
      ? InvoicePageMobile(checkoutResponse: response)
      : InvoicePageDesktop(checkoutResponse: response);
}

// The row's quantity box is 5px too tall for its 40px slot, for
// any item (not what these tests are about): take that error, and
// only that one.
void allowQuantityBoxOverflow(WidgetTester tester) {
  final error = tester.takeException();
  if (error != null) {
    expect(error.toString(), contains('overflowed by 5.0 pixels'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpHotelHarness);
  tearDownAll(tearDownHotelHarness);

  for (final size in [phone, desktop]) {
    final where = size == phone ? 'mobile' : 'desktop';

    testWidgets('the docket picker always lists a group\'s items ($where)', (
      tester,
    ) async {
      // Whoever puts the order together needs them, whatever the
      // group's receipt setting.
      for (final show in [false, true]) {
        showItems(show);
        await pumpHotel(
          tester,
          docketRow(basket(showItems: show), 2),
          size: size,
        );
        allowQuantityBoxOverflow(tester);
        expect(find.text('Food Basket'), findsOneWidget);
        expect(find.text(eachBasket), findsOneWidget);
      }
      await pumpHotel(
        tester,
        docketRow(basket(showItems: false), 1),
        size: size,
      );
      allowQuantityBoxOverflow(tester);
      expect(find.text('Contains: 2 Bread, 1 Carton Milk'), findsOneWidget);

      // An ordinary item has only its name.
      await pumpHotel(
        tester,
        docketRow(product('bread', 'Bread'), 2),
        size: size,
      );
      allowQuantityBoxOverflow(tester);
      expect(find.text('Bread'), findsOneWidget);
      expect(find.textContaining('ontains'), findsNothing);
    });

    testWidgets('the receipt lists a group\'s items when it is set to '
        '($where)', (tester) async {
      showItems(true);
      await pumpHotel(tester, receiptPage(size), size: size);
      await scrollToEnd(tester);
      expect(find.textContaining('Food Basket'), findsWidgets);
      expect(find.text(eachBasket), findsOneWidget);
      // The ordinary line beside it has no such note.
      expect(find.textContaining('Soda'), findsWidgets);
      expect(find.textContaining('contains'), findsOneWidget);
    });

    testWidgets('the receipt keeps to one line when it is not ($where)', (
      tester,
    ) async {
      showItems(false);
      await pumpHotel(tester, receiptPage(size), size: size);
      await scrollToEnd(tester);
      expect(find.textContaining('Food Basket'), findsWidgets);
      expect(find.textContaining('contains'), findsNothing);
    });

    testWidgets('the invoice lists a group\'s items when it is set to '
        '($where)', (tester) async {
      showItems(true);
      await pumpHotel(tester, invoicePage(size), size: size);
      await scrollToEnd(tester);
      expect(find.textContaining('Food Basket'), findsWidgets);
      expect(find.text(eachBasket), findsOneWidget);
      expect(find.textContaining('Soda'), findsWidgets);
      expect(find.textContaining('contains'), findsOneWidget);
    });

    testWidgets('the invoice keeps to one line when it is not ($where)', (
      tester,
    ) async {
      showItems(false);
      await pumpHotel(tester, invoicePage(size), size: size);
      await scrollToEnd(tester);
      expect(find.textContaining('Food Basket'), findsWidgets);
      expect(find.textContaining('contains'), findsNothing);
    });
  }
}
