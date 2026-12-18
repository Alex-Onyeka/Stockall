import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/booking_print_and_download.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/document_template_rules.dart';

import '../hotel_booking_orders_test.dart' as orders_test show line, receipt;
import 'document_fixtures.dart';

// The Booking Details summary (printed or downloaded from a booking's
// page) takes its header and closing remark from the Booking template,
// A4 and roll, like the booking receipts. The shop's old footer text is
// not read any more.

const String _bookingUuid = '61112222-3333-4444-5555-666677778888';

// Room 101, 3–5 Dec 2026, ₦100,000; ₦40,000 paid; one room service.
BookingRecord _booking() => BookingRecord(
  uuid: _bookingUuid,
  shopId: 7,
  roomUuid: 'room-1',
  roomName: 'Room 101',
  customerName: 'Ada Bello',
  customerUuid: 'cust-1',
  start: DateTime(2026, 12, 3, 12),
  end: DateTime(2026, 12, 5, 12),
  bookingType: BookingType.fullTime,
  billedHours: 48,
  subtotal: 100000,
  amount: 100000,
  departmentName: 'Front Desk',
  createdAt: DateTime(2026, 12, 1),
  amountPaid: 40000,
  comment: 'Late arrival',
  roomServices: [
    BookingRoomService(
      uuid: 'service-1',
      time: DateTime(2026, 12, 4, 9),
      note: 'Fresh towels',
      subStaffName: 'Bola',
      createdAt: DateTime(2026, 12, 4, 9),
      staffName: 'Ada',
    ),
  ],
);

const BookingMoney _money = BookingMoney(
  room: 100000,
  roomPaid: 40000,
  items: 0,
  itemsPaid: 0,
  invoicesOwed: 0,
  isCancelled: false,
);

void main() {
  // The shop's old footer text must not reach the summary.
  final shop = shopOf(
    showPhone: true,
    showAddress: true,
    bottomText: 'Old shop footer',
  );
  final logo = Uint8List.fromList(
    img.encodePng(img.Image(width: 60, height: 40)),
  );
  final assets = DocShopAssets(logo: logo, reference: '00007');
  final booking = _booking();
  final List<TempMainReceipt> payments = [
    buildBookingPaymentReceipt(
      booking: booking,
      entries: [PaymentEntry(method: PaymentMethods.cash, amount: 40000)],
      uuid: '71112222-3333-4444-5555-666677778888',
      createdAt: soldAt,
      staffId: 'staff-1',
      staffName: 'Ada',
    ),
  ];
  final services = roomServicesNewestFirst(booking);

  DocumentTemplate template(TemplateFormat format) => legacyDocumentTemplate(
    shopId: 7,
    shop: shop,
    type: TemplateDocType.booking,
    format: format,
  );

  DocLayout layoutWith(DocumentTemplate t) => bookingDetailsLayout(
    booking: booking,
    money: _money,
    payments: payments,
    orders: const [],
    services: services,
    shop: shop,
    assets: assets,
    template: t,
  );

  group('A4', () {
    test('the header is the Booking A4 template\'s', () {
      final t = template(TemplateFormat.a4).copyWith(
        showLogo: false,
        showName: true,
        showAddress: false,
        showPhone: true,
        showEmail: false,
        layout: 'centred',
        logoSize: 'small',
      );
      final header = layoutWith(t).sections.first as DocHeaderSection;
      expect(header.shop.logo, isNull);
      expect(header.shop.printsName, isTrue);
      expect(header.shop.contactLines, ['0803 123 4567']);
      expect(header.shop.layout, DocHeaderLayout.centred);
      expect(header.shop.logoSize, DocLogoSize.small);
      expect(header.shop.reference, 'Shop ID: 00007');

      final withLogo = layoutWith(
        t.copyWith(showLogo: true, showAddress: true, layout: 'compact'),
      ).sections.first as DocHeaderSection;
      expect(withLogo.shop.logo, logo);
      expect(withLogo.shop.layout, DocHeaderLayout.compact);
      expect(withLogo.shop.contactLines, [
        '12 Allen Avenue, Ikeja, Lagos',
        '0803 123 4567',
      ]);
    });

    test('the template\'s remark once, at the end, not in the footer', () {
      final layout = layoutWith(
        template(TemplateFormat.a4).copyWith(closingRemark: ' Enjoy your stay '),
      );
      expect(layout.sections.whereType<DocRemarkSection>(), hasLength(1));
      expect(
        (layout.sections.last as DocRemarkSection).text,
        'Enjoy your stay',
      );
      expect(layout.footer.left, 'Booking #611122');
      expect(layout.footer.message, isNull);
    });

    test('no remark on the template: none printed', () {
      for (final t in [
        template(TemplateFormat.a4).copyWith(clearClosingRemark: true),
        template(TemplateFormat.a4).copyWith(closingRemark: '   '),
      ]) {
        final layout = layoutWith(t);
        expect(layout.sections.whereType<DocRemarkSection>(), isEmpty);
        // The comment is the last thing on the page.
        expect(layout.sections.last, isA<DocTextSection>());
        expect(layout.footer.message, isNull);
      }
    });

    test('the body is unchanged', () {
      final sections =
          layoutWith(
            template(TemplateFormat.a4).copyWith(clearClosingRemark: true),
          ).sections;
      final title = sections[1] as DocTitleSection;
      expect(title.title, 'BOOKING DETAILS');
      expect(title.subtitle, 'Room 101');
      expect(sections.whereType<DocInfoBoxSection>(), hasLength(1));
      expect(sections.whereType<DocTotalsSection>(), hasLength(1));
      // Payments, orders, extra services and room services.
      expect(sections.whereType<DocTableSection>(), hasLength(4));
      expect(sections.whereType<DocBandSection>(), hasLength(5));
    });

    test('the PDF builds in every layout and logo size', () async {
      for (final layout in ['standard', 'centred', 'compact']) {
        for (final size in ['small', 'medium', 'large']) {
          final bytes = await buildBookingDetailsA4Pdf(
            booking: booking,
            money: _money,
            payments: payments,
            orders: const [],
            services: services,
            shop: shop,
            assets: assets,
            template: template(TemplateFormat.a4).copyWith(
              layout: layout,
              logoSize: size,
              closingRemark: 'Enjoy your stay',
            ),
            fonts: appFonts(),
          );
          expect(String.fromCharCodes(bytes.take(4)), '%PDF');
        }
      }
    });
  });

  group('roll', () {
    test('the PDF builds in every layout, logo size and paper', () async {
      for (final layout in ['centred', 'left']) {
        for (final size in ['small', 'medium', 'large']) {
          for (final remark in ['Enjoy your stay', null]) {
            for (final printerType in [1, 2]) {
              final bytes = await buildBookingDetailsRollPdf(
                booking: booking,
                money: _money,
                payments: payments,
                orders: const [],
                services: services,
                shop: shop,
                assets: assets,
                template: template(TemplateFormat.roll).copyWith(
                  layout: layout,
                  logoSize: size,
                  showLogo: size != 'small',
                  closingRemark: remark,
                  clearClosingRemark: remark == null,
                ),
                printerType: printerType,
                fonts: appFonts(),
              );
              expect(String.fromCharCodes(bytes.take(4)), '%PDF');
            }
          }
        }
      }
    });
  });

  // Extra Services' Order Service: service sales and invoices show under
  // EXTRA SERVICES (with the extra services recorded before Services),
  // not ORDERS.
  group('service orders', () {
    final withExtras =
        _booking()
          ..roomServices = [
            ..._booking().roomServices!,
            BookingRoomService(
              uuid: 'extra-1',
              time: DateTime(2026, 12, 3, 20),
              note: 'Ironing',
              subStaffName: 'Bola',
              createdAt: DateTime(2026, 12, 3, 20),
              staffName: 'Ada',
              amount: 1500,
              isExtra: true,
            ),
          ];
    final laundry = orders_test.line().copy(
      productName: 'Laundry',
      quantity: 2,
      revenue: 4000,
      unit: 'Service',
      serviceUuid: 'svc-laundry',
      serviceStatus: 'pending',
    );
    final entries = bookingOrderEntries(
      bookingUuid: _bookingUuid,
      receipts: [
        orders_test.receipt(
          '81112222-0000-0000-0000-000000000001',
          cash: 4000,
          bookingUuid: _bookingUuid,
          items: [laundry],
          at: DateTime(2026, 12, 4, 10),
        )..subStaffName = 'Chi',
        orders_test.receipt(
          '91112222-0000-0000-0000-000000000001',
          cash: 1000,
          bookingUuid: _bookingUuid,
          items: [orders_test.line()],
          at: DateTime(2026, 12, 4, 11),
        ),
      ],
      invoices: const [],
      orders: const [],
    );
    final money = bookingMoneyOf(withExtras, entries);

    List<DocSection> sections() =>
        bookingDetailsLayout(
          booking: withExtras,
          money: money,
          payments: payments,
          orders: entries,
          services: roomServicesNewestFirst(withExtras),
          shop: shop,
          assets: assets,
          template: template(TemplateFormat.a4),
        ).sections;

    DocTableSection tableAfter(String band) {
      final all = sections();
      final at = all.indexWhere((s) => s is DocBandSection && s.text == band);
      return all.skip(at).whereType<DocTableSection>().first;
    }

    test('EXTRA SERVICES: the service order\'s lines and the older '
        'ones, newest first', () {
      final table = tableAfter('EXTRA SERVICES');
      expect(table.columns.map((c) => c.title), [
        'Time',
        'Service',
        'Status',
        'Attendant',
        'Staff',
        'Amount',
      ]);
      final rows = table.rows.map((r) => r.cells).toList();
      expect(rows, hasLength(2));
      expect(rows[0][1], 'Laundry, 2 Services, Service Sale #81112');
      expect(rows[0][2], 'Pending');
      expect(rows[0][3], 'Chi');
      expect(rows[1][1], 'Ironing (recorded before Services)');
      expect(rows[1][2], '-');
      expect(rows[1][3], 'Bola');
    });

    test('ORDERS lists the item sale only', () {
      final rows = tableAfter('ORDERS (SALES, INVOICES & ORDERS)').rows;
      expect(rows.map((r) => r.cells.first), ['#91112']);
    });

    test('totals: Extra Services Total has both kinds; Orders Total the '
        'items', () {
      final totals = sections().whereType<DocTotalsSection>().single.rows;
      String? value(String label) =>
          totals.where((r) => r.label == label).firstOrNull?.value;
      expect(value('Extra Services Total'), contains('5,500'));
      expect(value('Orders Total'), contains('1,000'));
    });

    test('the roll PDF builds with them', () async {
      final bytes = await buildBookingDetailsRollPdf(
        booking: withExtras,
        money: money,
        payments: payments,
        orders: entries,
        services: roomServicesNewestFirst(withExtras),
        shop: shop,
        assets: assets,
        template: template(TemplateFormat.roll),
        printerType: 1,
        fonts: appFonts(),
      );
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('booking_print_and_download.dart', () {
    final code = File(
      'lib/constants/booking_print_and_download.dart',
    ).readAsLinesSync().where((l) => !l.trimLeft().startsWith('//')).join('\n');

    test('draws the shared header and remark, none of its own', () {
      // The A4, roll PDF and ESC/POS headers all come from the template.
      expect('templateDocShop(shop, assets, template)'.allMatches(code), hasLength(3));
      expect(code, contains('DocRemarkSection(remark)'));
      expect(code, contains('rollPdfHeader('));
      expect(code, contains('rollPdfRemark('));
      // The old shop flags and footer text are gone.
      expect(code, isNot(contains('docShopFrom(')));
      expect(code, isNot(contains('bottomText')));
      expect(code, isNot(contains('docShop.logoIsWide ? 25 : 60')));
    });

    test('print and download pass the Booking template of the format', () {
      // Download and A4 print.
      expect(
        RegExp(
          r'TemplateDocType\.booking,\s+TemplateFormat\.a4,',
        ).allMatches(code),
        hasLength(2),
      );
      // Roll print.
      expect(
        RegExp(
          r'TemplateDocType\.booking,\s+TemplateFormat\.roll,',
        ).allMatches(code),
        hasLength(1),
      );
      expect(code, isNot(contains('TemplateDocType.receipt')));
    });
  });
}
