import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart' show buildReceiptRollPdf;
import 'package:stockall/constants/invoice_print_and_download.dart'
    show buildInvoiceRollPdf;
import 'package:stockall/constants/order_print_and_download.dart'
    show buildOrderRollPdf;
import 'package:stockall/constants/sales_docket_print_download.dart';
import 'package:stockall/main.dart' show returnOrdersProvider;
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/services/documents/docket_document.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/documents/template_preview_samples.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';
import 'package:stockall/services/printing/escpos_receipt.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Printed documents: an appointment's time and staff under its service,
// and an order's cancelled and No Show services marked, not charged and
// out of the totals. The PDFs' text can't be read back, so the roll
// PDFs are built and their ESC/POS twins, which print the same notes,
// are read.

final start = DateTime(2026, 12, 14, 10);
const time = 'Mon 14 Dec 2026, 10:00 AM';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final shop = docShopFrom(docs.shopOf(), reference: '00007');
  final fmt = docs.naira;

  // 2 Soda (₦1,000) and 2.5 hours of Consultation (₦12,500).
  List<TempProductSaleRecord> sold({
    bool booked = true,
    String? staff = 'Amaka',
    bool invoice = false,
  }) => sales.buildSaleRecords(
    cartItems: [
      sodaLine(2, uuid: 'doc-soda'),
      serviceCartLine(
          service: consultation(),
          quantity: 2.5,
          uuid: 'doc-svc',
          scheduledStart: booked ? start : null,
        )
        ..assignedStaffType = staff == null ? null : 'staff'
        ..assignedStaffId = staff == null ? null : 'a1'
        ..assignedStaffName = staff,
    ],
    createdAt: docs.soldAt,
    shopId: 1,
    staffId: 'staff-a',
    staffName: 'Ada',
    customerUuid: null,
    customerName: null,
    departmentName: null,
    departmentUuid: null,
    receiptUuid: invoice ? null : docs.receiptUuid,
    invoiceUuid: invoice ? docs.invoiceUuid : null,
  );

  // The order's service: 2.5 hours at ₦5,000, [delivered] hours of it
  // delivered, less [off] for each ₦1 (a line or order discount).
  OrderItems consult({
    String status = 'booked',
    double delivered = 0,
    double rate = 0,
    String? staff = 'Amaka',
  }) => docs.orderLine(
      name: 'Consultation',
      quantity: 2.5,
      remaining: 2.5 - delivered,
      originalCostPerBase: 5000,
      units: serviceCartProduct(consultation()).unitsList!,
      unitUuid: serviceUnitUuid(consultUuid),
      discountedAmount: 12500 * rate,
    )
    ..revenue = 5000 * (1 - rate)
    ..serviceUuid = consultUuid
    ..serviceStatus = status
    ..scheduledStart = start
    ..assignedStaffType = staff == null ? null : 'staff'
    ..assignedStaffId = staff == null ? null : 'a1'
    ..assignedStaffName = staff
    ..isProductManaged = false;

  OrderItems soda({double rate = 0}) => docs.orderLine(
      name: 'Managed Soda',
      quantity: 2,
      remaining: 2,
      originalCostPerBase: 500,
      units: [sodaUnit.copyWith()],
      unitUuid: sodaUnit.uuid,
      discountedAmount: 1000 * rate,
    )
    ..revenue = 500 * (1 - rate)
    ..productUuid = sodaUuid;

  Orders order(
    List<OrderItems> items, {
    double? vat,
    double? percent,
    double? fixed,
  }) {
    double sum(double Function(OrderItems i) f) =>
        items.fold(0, (a, i) => a + f(i));
    return docs.orderOf(
      items: items,
      total: sum((i) => i.getTotalRevenue()) * (1 + (vat ?? 0) / 100),
      originalCost: sum((i) => i.getTotalOriginalSellingPrice()),
      vat: vat,
      generalDiscount: percent,
      fixedDiscount: fixed,
    );
  }

  // The order after its service moved to [status].
  Orders calledOff(Orders o, String status) {
    final before = [for (final i in o.orderItems) i.copyWith()];
    for (final i in o.orderItems) {
      if (i.isServiceLine) i.serviceStatus = status;
    }
    return o..recountTotal(before: before);
  }

  SalesDocument orderDoc(Orders o) =>
      orderDocument(order: o, receipts: const [], shop: shop, fmt: fmt);
  SalesDocument receiptDoc(List<TempProductSaleRecord> lines) =>
      receiptDocument(
        receipt: docs.receiptOf(cash: 13500, originalCost: 13500)
          ..items = lines,
        records: lines,
        staffName: 'Ada',
        shop: shop,
        fmt: fmt,
      );
  SalesDocument invoiceDoc(List<TempProductSaleRecord> lines) =>
      invoiceDocument(
        invoice: docs.invoiceOf(total: 13500, originalCost: 13500)
          ..items = lines,
        records: lines,
        receipts: const [],
        shop: shop,
        fmt: fmt,
      );

  // The notes under each row of the line tables.
  List<List<String>> rowNotes(DocLayout layout) => [
    for (final table in layout.sectionsOf<DocTableSection>())
      if (table.emptyText == 'No items')
        for (final row in table.rows) row.notes,
  ];
  String roll(SalesDocument doc, PosPaper paper) =>
      buildRollEscPos(doc, fmt, paper: paper).preview;
  DocLine service(SalesDocument doc) =>
      doc.lines.singleWhere((l) => l.isService);
  String field(SalesDocument doc, String label) =>
      doc.info.singleWhere((f) => f.label == label).value;

  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  group('the notes', () {
    test('time with its year, then staff; nothing for a walk-in', () {
      List<String> notes({bool booked = true, String? staff = 'Amaka'}) =>
          serviceLineNotes(sold(booked: booked, staff: staff).last);
      expect(notes(), [time, 'Staff: Amaka']);
      expect(notes(staff: null), [time]);
      expect(notes(staff: ' '), [time]);
      expect(notes(booked: false), ['Staff: Amaka']);
      expect(notes(booked: false, staff: null), isEmpty);
      expect(serviceLineNotes(sold().first), isEmpty);
    });
  });

  group('A4 and thermal', () {
    final documents = <String, SalesDocument Function(bool booked)>{
      'receipt':
          (b) => receiptDoc(sold(booked: b, staff: b ? 'Amaka' : null)),
      'invoice':
          (b) => invoiceDoc(
            sold(booked: b, staff: b ? 'Amaka' : null, invoice: true),
          ),
      'order':
          (b) => orderDoc(
            order([
              soda(),
              b
                  ? consult()
                  : (consult(staff: null)..scheduledStart = null),
            ]),
          ),
    };
    for (final entry in documents.entries) {
      test('${entry.key}: under the service only', () {
        final doc = entry.value(true);
        expect(rowNotes(salesDocumentLayout(doc, fmt)), [
          isEmpty,
          [time, 'Staff: Amaka'],
        ]);
        final plain = entry.value(false);
        expect(rowNotes(salesDocumentLayout(plain, fmt)), [isEmpty, isEmpty]);
        for (final paper in PosPaper.values) {
          final text = roll(doc, paper);
          expect(text, contains(time));
          expect(text, contains('Staff: Amaka'));
          expect(
            text.indexOf(time),
            greaterThan(text.lastIndexOf('Consultation')),
          );
          expect(roll(plain, paper), isNot(contains('Staff: Amaka')));
        }
      });
    }

    test('a name saved as "Amaka null" prints without the "null"', () {
      for (final doc in [
        receiptDoc(sold(staff: 'Amaka null')),
        invoiceDoc(sold(staff: 'Amaka null', invoice: true)),
        orderDoc(order([soda(), consult(staff: 'Amaka null')])),
      ]) {
        expect(service(doc).notes, [time, 'Staff: Amaka']);
        for (final paper in PosPaper.values) {
          expect(roll(doc, paper), isNot(contains('null')));
        }
      }
    });
  });

  group('an order with a service called off', () {
    for (final status in ['cancelled', 'no_show']) {
      final label = status == 'cancelled' ? 'Cancelled' : 'No Show';
      test('$label: marked, not charged, nothing outstanding', () {
        final doc = orderDoc(calledOff(order([soda(), consult()]), status));
        final line = service(doc);
        expect(line.amount, 0);
        expect(line.unitPrice, 5000);
        expect(line.quantity, 2.5);
        expect(line.delivered, 0);
        expect(line.outstanding, 0);
        expect(line.notes, [
          '$label - ₦12,500.00 not charged',
          time,
          'Staff: Amaka',
        ]);
        expect(doc.totals.subtotal, 1000);
        expect(doc.totals.total, 1000);
        expect(field(doc, 'Delivery'), 'Not delivered');
        expect(field(doc, 'Payment'), 'Unpaid');
      });

      test('$label after part was delivered: that part is charged', () {
        final doc = orderDoc(
          calledOff(order([soda(), consult(delivered: 1)]), status),
        );
        final line = service(doc);
        expect(line.amount, 5000);
        expect(line.delivered, 1);
        expect(line.outstanding, 0);
        expect(line.notes.first, '$label - ₦7,500.00 not charged');
        expect(doc.totals.total, 6000);
      });
    }

    test('other statuses change nothing', () {
      for (final status in ['booked', 'in_progress', 'completed']) {
        final line = service(orderDoc(order([soda(), consult(status: status)])));
        expect(line.amount, 12500);
        expect(line.outstanding, 2.5);
        expect(line.notes, [time, 'Staff: Amaka']);
      }
    });

    // Every kind of discount, with and without VAT, and the service
    // undelivered or partly delivered.
    for (final discount in ['none', 'line', 'percent', 'fixed']) {
      for (final vat in [null, 7.5]) {
        for (final delivered in [0.0, 1.0]) {
          test('rows add up to the saved total: $discount discount, '
              'VAT $vat, $delivered delivered', () {
            final rate = discount == 'none' ? 0.0 : 0.1;
            final o = calledOff(
              order(
                [
                  soda(rate: rate),
                  consult(rate: rate, delivered: delivered),
                ],
                vat: vat,
                percent: discount == 'percent' ? 10 : null,
                fixed: discount == 'fixed' ? 1350 : null,
              ),
              'cancelled',
            );
            final net = (1000 + 5000 * delivered) * (1 - rate);
            expect(o.total, closeTo(net * (1 + (vat ?? 0) / 100), 0.001));

            final t = orderDoc(o).totals;
            expect(t.subtotal, closeTo(1000 + 5000 * delivered, 0.001));
            expect(
              t.subtotal - t.itemDiscounts - t.discount + t.vat,
              closeTo(o.total!, 0.001),
            );
            // The order page and the roll PDF read these.
            final provider = returnOrdersProvider();
            expect(
              provider.getDiscountAmountForOrder(o),
              closeTo(t.discount, 0.001),
            );
            expect(provider.getVATForOrder(o), closeTo(t.vat, 0.001));
          });
        }
      }
    }

    test('every line called off: the document reads Cancelled', () {
      final doc = orderDoc(calledOff(order([consult()]), 'cancelled'));
      expect(doc.totals.total, 0);
      expect(field(doc, 'Payment'), 'Cancelled');
      expect(field(doc, 'Delivery'), 'Cancelled');
      final layout = salesDocumentLayout(doc, fmt);
      final title = layout.sectionsOf<DocTitleSection>().first;
      expect(title.badge?.toUpperCase(), 'CANCELLED');
      expect(title.badgeTone, DocBadgeTone.alert);
    });

    test('a receipt or invoice still charges a cancelled service', () {
      final lines = sold(invoice: true)..last.serviceStatus = 'cancelled';
      final line = service(invoiceDoc(lines));
      expect(line.amount, 12500);
      expect(line.notes, ['Cancelled', time, 'Staff: Amaka']);
    });
  });

  group('dockets and template previews', () {
    test('a cart line carries its notes; a ticket shows them too', () {
      final line = docketLineOf(
        serviceCartLine(
            service: consultation(),
            quantity: 1,
            uuid: 'docket-svc',
            scheduledStart: start,
          )
          ..assignedStaffType = 'staff'
          ..assignedStaffId = 'a1'
          ..assignedStaffName = 'Amaka',
      );
      expect(line.notes, [time, 'Staff: Amaka']);
      expect(docketLineOf(sodaLine(1, uuid: 'soda')).notes, isEmpty);
      for (final withTotals in [true, false]) {
        final layout = docketA4Layout(
          withTotals: withTotals,
          shop: shop,
          info: DocketInfo(
            department: '',
            staff: 'Ada',
            waiter: '',
            table: '',
            ticketNo: '1',
            date: docs.soldAt,
          ),
          lines: [line],
          fmt: fmt,
        );
        expect(rowNotes(layout), [
          [time, 'Staff: Amaka'],
        ]);
      }
    });

    test('the samples show a service with a time and staff', () async {
      for (final type in [
        TemplateDocType.receipt,
        TemplateDocType.invoice,
        TemplateDocType.order,
        TemplateDocType.docket,
      ]) {
        final notes = rowNotes(sampleA4Layout(type, shop, fmt));
        expect(notes.last, ['Sat 5 Dec 2026, 10:00 AM', 'Staff: Amaka Eze']);
        expect(notes.take(notes.length - 1), everyElement(isEmpty));
        for (final paper in PosPaper.values) {
          final bytes = await sampleRollPdf(
            type,
            shop,
            fmt,
            paper: paper,
            fonts: docs.appFonts(),
          );
          expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        }
      }
    });
  });

  testWidgets('the older roll builders print the same notes', (tester) async {
    late BuildContext context;
    await pumpSales(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    final appShop = ShopProvider().userShops.first;
    const longName = 'Oluwaseun Adebayo-Williamson Okonkwo';
    for (final printerType in [1, 2]) {
      String flat(String text) => text.replaceAll(RegExp(r'\s+'), ' ');
      final lines = sold(staff: longName);
      final receipt = docs.receiptOf(cash: 13500, originalCost: 13500)
        ..items = lines;
      final invoiceLines = sold(staff: longName, invoice: true);
      final invoice = docs.invoiceOf(total: 13500, originalCost: 13500)
        ..items = invoiceLines;
      final o = calledOff(
        order([soda(rate: 0.1), consult(staff: longName, rate: 0.1)]),
        'no_show',
      );
      final printed = [
        buildReceiptEscPos(
          receipt: receipt,
          records: lines,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
          printLogo: false,
        ).preview,
        buildInvoiceEscPos(
          invoice: invoice,
          records: invoiceLines,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
          printLogo: false,
        ).preview,
        buildOrderEscPos(
          order: o,
          records: o.orderItems,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
          printLogo: false,
        ).preview,
      ];
      for (final text in printed) {
        expect(flat(text), contains(time));
        expect(flat(text), contains('Staff: $longName'));
      }
      expect(flat(printed.last), contains('No Show - '));
      expect(flat(printed.last), contains('11,250'));
      expect(printed.last, isNot(contains('Remaining')));
      // Item discounts: the soda's ₦100 only.
      expect(flat(printed.last), contains('Item Discounts:'));
      expect(printed.last, isNot(contains('1,350')));

      for (final build in <Future<Uint8List> Function()>[
        () => buildReceiptRollPdf(
          receipt: receipt,
          records: lines,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
        ),
        () => buildInvoiceRollPdf(
          invoice: invoice,
          receipts: const [],
          records: invoiceLines,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
        ),
        () => buildOrderRollPdf(
          order: o,
          records: o.orderItems,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
        ),
      ]) {
        final bytes = await tester.runAsync(build);
        expect(String.fromCharCodes(bytes!.take(5)), '%PDF-');
      }
    }
    expect(tester.takeException(), isNull);
  });
}
