import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/local_database/document_templates/document_templates_func.dart';
import 'package:stockall/pages/shop_setup/document_templates/edit_templates_page.dart';
import 'package:stockall/providers/document_template_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/services/documents/document_template_rules.dart';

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
    test('nothing saved: what the shop\'s receipt settings give', () async {
      await DocumentTemplatesFunc().clearAllTemplates();
      for (final format in TemplateFormat.values) {
        final booking = templates.templateFor(TemplateDocType.booking, format);
        final receipt = templates.templateFor(TemplateDocType.receipt, format);
        expect(booking.type, TemplateDocType.booking);
        expect(booking.shopId, _shopId);
        expect(
          bookingTemplateFromReceipt(receipt).sameSettingsAs(booking),
          isTrue,
          reason: format.name,
        );
      }
    });

    test('a saved Receipt template and no Booking one: the Receipt\'s', () async {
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
      expect(a4.closingRemark, isNot('Saved receipt remark'));
    });

    test('a saved Booking template wins, and leaves Receipt alone', () async {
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
      expect(receipt.closingRemark, 'Saved receipt remark');

      await DocumentTemplatesFunc().clearAllTemplates();
    });
  });

  group('Edit Templates', () {
    const desktop = Size(1280, 900);

    for (final entry in {'phone': phone, 'desktop': desktop}.entries) {
      testWidgets('lists Booking with Manage Hotel on (${entry.key})', (
        tester,
      ) async {
        ShopProvider().userShop()!.manageHotel = true;
        await pumpHotel(tester, const EditTemplatesPage(), size: entry.value);
        expect(find.text('Edit Templates'), findsOneWidget);
        await scrollToEnd(tester);
        expect(find.text('Booking'), findsOneWidget);
        expect(
          find.text('Booking receipts and booking summaries'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('no Booking with Manage Hotel off (${entry.key})', (
        tester,
      ) async {
        ShopProvider().userShop()!.manageHotel = false;
        addTearDown(() => ShopProvider().userShop()!.manageHotel = true);
        await pumpHotel(tester, const EditTemplatesPage(), size: entry.value);
        await scrollToEnd(tester);
        // The last card is Reports.
        expect(find.text('Reports'), findsOneWidget);
        expect(find.text('Booking'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
