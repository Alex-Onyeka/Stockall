import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/constants/booking_print_and_download.dart';
import 'package:stockall/local_database/document_templates/document_templates_func.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart'
    show ExportAlign;
import 'package:stockall/pages/report/components/export/report_roll_builder.dart'
    show RollPaper, RollText;
import 'package:stockall/pages/shop_setup/document_templates/edit_templates_page.dart';
import 'package:stockall/providers/document_template_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_template_rules.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/printing/app_printer_service.dart';

import 'hotel_screen_harness.dart';

// The Booking document template: which template a booking receipt
// prints with before and after the shop saves one, and Edit Templates
// listing Booking only while Manage Hotel is on (phone and desktop).
//
// The plain tests come first: they write to Hive on the real clock,
// before any page is pumped.

const int _shopId = 1;

DocumentTemplate _row(
  TemplateDocType type,
  TemplateFormat format, {
  required String layout,
  required String remark,
}) => legacyDocumentTemplate(
  shopId: _shopId,
  shop: ShopProvider().userShop(),
  type: type,
  format: format,
).copyWith(layout: layout, closingRemark: remark);

void main() {
  setUpAll(setUpHotelHarness);
  tearDownAll(tearDownHotelHarness);

  // Created after the harness has started Supabase.
  late DocumentTemplateProvider templates;
  setUpAll(() => templates = DocumentTemplateProvider());

  group('the template a booking receipt prints with', () {
    test(
      'nothing saved: what the shop\'s receipt settings give',
      () async {
        await DocumentTemplatesFunc().clearAllTemplates();
        for (final format in TemplateFormat.values) {
          final booking = templates.templateFor(
            TemplateDocType.booking,
            format,
          );
          final receipt = templates.templateFor(
            TemplateDocType.receipt,
            format,
          );
          expect(booking.type, TemplateDocType.booking);
          expect(booking.shopId, _shopId);
          expect(
            bookingTemplateFromReceipt(
              receipt,
            ).sameSettingsAs(booking),
            isTrue,
            reason: format.name,
          );
        }
      },
    );

    test(
      'a saved Receipt template and no Booking one: the Receipt\'s',
      () async {
        await DocumentTemplatesFunc().clearAllTemplates();
        await DocumentTemplatesFunc().upsertTemplate(
          _row(
            TemplateDocType.receipt,
            TemplateFormat.roll,
            layout: 'left',
            remark: 'Saved receipt remark',
          ),
        );
        final roll = templates.templateFor(
          TemplateDocType.booking,
          TemplateFormat.roll,
        );
        expect(roll.type, TemplateDocType.booking);
        expect(roll.layout, 'left');
        expect(roll.closingRemark, 'Saved receipt remark');

        // Only that format: the A4 one still comes from the settings.
        final a4 = templates.templateFor(
          TemplateDocType.booking,
          TemplateFormat.a4,
        );
        expect(a4.layout, 'standard');
        expect(
          a4.closingRemark,
          isNot('Saved receipt remark'),
        );
      },
    );

    test(
      'a saved Booking template wins, and leaves Receipt alone',
      () async {
        await DocumentTemplatesFunc().upsertTemplate(
          _row(
            TemplateDocType.booking,
            TemplateFormat.roll,
            layout: 'centred',
            remark: 'Enjoy your stay',
          ),
        );
        final booking = templates.templateFor(
          TemplateDocType.booking,
          TemplateFormat.roll,
        );
        expect(booking.layout, 'centred');
        expect(booking.closingRemark, 'Enjoy your stay');

        final receipt = templates.templateFor(
          TemplateDocType.receipt,
          TemplateFormat.roll,
        );
        expect(receipt.layout, 'left');
        expect(
          receipt.closingRemark,
          'Saved receipt remark',
        );

        await DocumentTemplatesFunc().clearAllTemplates();
      },
    );
  });

  group(
    'booking details print & download obey template and printer settings',
    () {
      BookingRecord sampleBooking() => BookingRecord(
        uuid: '12345678-1111-2222-3333-444455556666',
        shopId: _shopId,
        roomUuid: 'room-1',
        roomName: 'Deluxe 101',
        customerName: 'Ada Lovelace',
        start: DateTime(2026, 12, 10, 14),
        end: DateTime(2026, 12, 12, 12),
        bookingType: BookingType.fullTime,
        billedHours: 48,
        subtotal: 80000,
        amount: 80000,
        createdAt: DateTime(2026, 12, 10, 10),
        amountPaid: 40000,
      );

      const sampleMoney = BookingMoney(
        room: 80000,
        roomPaid: 40000,
        items: 0,
        itemsPaid: 0,
        invoicesOwed: 0,
        isCancelled: false,
      );

      test(
        'buildBookingDetailsPdfForSettings switches between A4 and Roll (58mm/80mm)',
        () async {
          await DocumentTemplatesFunc().clearAllTemplates();
          await DocumentTemplatesFunc().upsertTemplate(
            _row(
              TemplateDocType.booking,
              TemplateFormat.a4,
              layout: 'centred',
              remark: 'A4 Booking Remark',
            ),
          );
          await DocumentTemplatesFunc().upsertTemplate(
            _row(
              TemplateDocType.booking,
              TemplateFormat.roll,
              layout: 'left',
              remark: 'Roll Booking Remark',
            ),
          );

          final shop = ShopProvider().userShop()!;
          final booking = sampleBooking();
          const assets = DocShopAssets();

          final a4Bytes =
              await buildBookingDetailsPdfForSettings(
                booking: booking,
                money: sampleMoney,
                payments: const [],
                orders: const [],
                services: const [],
                shop: shop,
                assets: assets,
                settings: const AppPrinterSettings(
                  documentType: AppPrintDocumentType.a4,
                  paper: PosPaper.mm80,
                  cutPaper: true,
                ),
              );
          final roll58Bytes =
              await buildBookingDetailsPdfForSettings(
                booking: booking,
                money: sampleMoney,
                payments: const [],
                orders: const [],
                services: const [],
                shop: shop,
                assets: assets,
                settings: const AppPrinterSettings(
                  documentType: AppPrintDocumentType.roll,
                  paper: PosPaper.mm58,
                  cutPaper: true,
                ),
              );
          final roll80Bytes =
              await buildBookingDetailsPdfForSettings(
                booking: booking,
                money: sampleMoney,
                payments: const [],
                orders: const [],
                services: const [],
                shop: shop,
                assets: assets,
                settings: const AppPrinterSettings(
                  documentType: AppPrintDocumentType.roll,
                  paper: PosPaper.mm80,
                  cutPaper: true,
                ),
              );

          expect(a4Bytes, isNotEmpty);
          expect(roll58Bytes, isNotEmpty);
          expect(roll80Bytes, isNotEmpty);
          // A4 and roll PDFs differ in page size & layout, and 58mm vs 80mm differ.
          expect(a4Bytes.length, isNot(roll80Bytes.length));
          expect(
            roll58Bytes.length,
            isNot(roll80Bytes.length),
          );

          // Verify ESC/POS roll lines obey the saved Booking Roll template.
          final rollTemplate = templates.templateFor(
            TemplateDocType.booking,
            TemplateFormat.roll,
          );
          final rollLines = bookingDetailsRollLines(
            booking: booking,
            money: sampleMoney,
            payments: const [],
            orders: const [],
            services: const [],
            shop: shop,
            assets: assets,
            template: rollTemplate,
            paper: RollPaper.mm80,
          );
          final remarkLines =
              rollLines
                  .whereType<RollText>()
                  .where(
                    (l) => l.text == 'ROLL BOOKING REMARK',
                  )
                  .toList();
          expect(remarkLines, hasLength(1));
          expect(
            remarkLines.single.align,
            ExportAlign.left,
          );

          await DocumentTemplatesFunc().clearAllTemplates();
        },
      );
    },
  );

  group('Edit Templates', () {
    const desktop = Size(1280, 900);

    for (final entry
        in {'phone': phone, 'desktop': desktop}.entries) {
      testWidgets(
        'lists Booking with Manage Hotel on (${entry.key})',
        (tester) async {
          ShopProvider().userShop()!.manageHotel = true;
          await pumpHotel(
            tester,
            const EditTemplatesPage(),
            size: entry.value,
          );
          expect(
            find.text('Edit Templates'),
            findsOneWidget,
          );
          await scrollToEnd(tester);
          expect(find.text('Booking'), findsOneWidget);
          expect(
            find.text(
              'Booking receipts and booking summaries',
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'no Booking with Manage Hotel off (${entry.key})',
        (tester) async {
          ShopProvider().userShop()!.manageHotel = false;
          addTearDown(
            () =>
                ShopProvider().userShop()!.manageHotel =
                    true,
          );
          await pumpHotel(
            tester,
            const EditTemplatesPage(),
            size: entry.value,
          );
          await scrollToEnd(tester);
          // The last card is Reports.
          expect(find.text('Reports'), findsOneWidget);
          expect(find.text('Booking'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
