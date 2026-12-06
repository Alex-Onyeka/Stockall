import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/services/documents/document_template_rules.dart';

import 'document_fixtures.dart';

// The template a shop prints with before it saves one (it must match
// the backfill in 20261205120000_add_document_templates.sql), the
// clean-up applied before printing and saving, and the JSON sent to
// Supabase.

DocumentTemplate _legacy(
  TemplateDocType type, {
  TemplateFormat format = TemplateFormat.a4,
  bool noShop = false,
  void Function(TempShopClass shop)? edit,
}) {
  final shop = shopOf(
    showPhone: true,
    showAddress: true,
    bottomText: '  No refund, please  ',
  );
  shop.showEmail = false;
  shop.showShopName = false;
  shop.showFacebookTop = true;
  shop.showInstaTop = true;
  edit?.call(shop);
  return legacyDocumentTemplate(
    shopId: 7,
    shop: noShop ? null : shop,
    type: type,
    format: format,
  );
}

void main() {
  group('legacyDocumentTemplate', () {
    test('sales documents copy the shop receipt settings', () {
      for (final type in [
        TemplateDocType.receipt,
        TemplateDocType.invoice,
        TemplateDocType.order,
        TemplateDocType.purchase,
        TemplateDocType.expense,
      ]) {
        final t = _legacy(type);
        expect(t.shopId, 7, reason: type.name);
        expect(t.documentType, type.name);
        expect(t.format, 'a4');
        expect(t.layout, 'standard');
        expect(t.showLogo, isTrue, reason: type.name);
        expect(t.showName, isFalse, reason: type.name);
        expect(t.logoSize, 'medium');
        expect(t.showAddress, isTrue, reason: type.name);
        expect(t.showPhone, isTrue, reason: type.name);
        expect(t.showEmail, isFalse, reason: type.name);
        expect(t.showFacebook, isTrue, reason: type.name);
        expect(t.showInstagram, isTrue, reason: type.name);
        expect(t.closingRemark, 'No refund, please', reason: type.name);
      }
    });

    test('roll templates start centred, A4 standard', () {
      expect(
        _legacy(TemplateDocType.receipt, format: TemplateFormat.roll).layout,
        'centred',
      );
      expect(_legacy(TemplateDocType.receipt).layout, 'standard');
    });

    test('dockets keep their name-only header', () {
      final t = _legacy(TemplateDocType.docket);
      expect(t.showLogo, isFalse);
      expect(t.showName, isTrue);
      expect(t.showAddress, isFalse);
      expect(t.showPhone, isFalse);
      expect(t.showEmail, isFalse);
      expect(t.showFacebook, isFalse);
      expect(t.showInstagram, isFalse);
      expect(t.closingRemark, 'No refund, please');
    });

    test('reports keep name and contacts, no logo, socials or remark', () {
      final t = _legacy(TemplateDocType.report);
      expect(t.showLogo, isFalse);
      expect(t.showName, isTrue);
      expect(t.showAddress, isTrue);
      expect(t.showPhone, isTrue);
      expect(t.showEmail, isFalse);
      expect(t.showFacebook, isFalse);
      expect(t.showInstagram, isFalse);
      expect(t.closingRemark, isNull);
    });

    test('unset switches fall back as each document did', () {
      void unset(TempShopClass shop) {
        shop.showAddress = null;
        shop.showPhone = null;
        shop.showEmail = null;
        shop.showShopName = null;
        shop.showFacebookTop = null;
        shop.showInstaTop = null;
      }

      final receipt = _legacy(TemplateDocType.receipt, edit: unset);
      expect(receipt.showAddress, isFalse);
      expect(receipt.showPhone, isFalse);
      expect(receipt.showEmail, isTrue);
      expect(receipt.showName, isTrue);
      expect(receipt.showFacebook, isFalse);
      expect(receipt.showInstagram, isFalse);

      // The report exports showed address and phone when unset.
      final report = _legacy(TemplateDocType.report, edit: unset);
      expect(report.showAddress, isTrue);
      expect(report.showPhone, isTrue);
      expect(report.showEmail, isTrue);
    });

    test('remark: thank-you line when the shop has none', () {
      void blank(TempShopClass shop) => shop.bottomText = '   ';
      for (final type in [
        TemplateDocType.receipt,
        TemplateDocType.invoice,
        TemplateDocType.order,
        TemplateDocType.docket,
      ]) {
        expect(
          _legacy(type, edit: blank).closingRemark,
          defaultClosingRemark,
          reason: type.name,
        );
      }
      expect(_legacy(TemplateDocType.purchase, edit: blank).closingRemark, isNull);
      expect(_legacy(TemplateDocType.expense, edit: blank).closingRemark, isNull);
      expect(_legacy(TemplateDocType.report, edit: blank).closingRemark, isNull);
    });

    test('no shop: the table defaults', () {
      final t = _legacy(TemplateDocType.invoice, noShop: true);
      expect(t.showLogo, isTrue);
      expect(t.showName, isTrue);
      expect(t.showAddress, isFalse);
      expect(t.showPhone, isFalse);
      expect(t.showEmail, isTrue);
      expect(t.closingRemark, defaultClosingRemark);
    });
  });

  group('booking', () {
    test('before a shop saves one: as its receipt settings give', () {
      for (final format in TemplateFormat.values) {
        final booking = _legacy(TemplateDocType.booking, format: format);
        final receipt = _legacy(TemplateDocType.receipt, format: format);
        expect(booking.documentType, 'booking');
        expect(booking.type, TemplateDocType.booking);
        expect(booking.format, format.name);
        // Everything else is the receipt's.
        expect(
          bookingTemplateFromReceipt(receipt).sameSettingsAs(booking),
          isTrue,
          reason: format.name,
        );
      }
    });

    test('the thank-you line when the shop has no footer text', () {
      expect(
        _legacy(
          TemplateDocType.booking,
          edit: (shop) => shop.bottomText = null,
        ).closingRemark,
        defaultClosingRemark,
      );
    });

    test('bookingTemplateFromReceipt copies a saved Receipt template', () {
      final receipt = _legacy(
        TemplateDocType.receipt,
        format: TemplateFormat.roll,
      ).copyWith(
        layout: 'left',
        logoSize: 'large',
        showLogo: false,
        showName: true,
        showPhone: false,
        closingRemark: 'See you again',
        updatedAt: DateTime(2026, 12, 1),
      );
      final booking = bookingTemplateFromReceipt(receipt);
      expect(booking.templateKey, '7:booking:roll');
      expect(booking.layout, 'left');
      expect(booking.logoSize, 'large');
      expect(booking.showLogo, isFalse);
      expect(booking.showName, isTrue);
      expect(booking.showPhone, isFalse);
      expect(booking.showAddress, receipt.showAddress);
      expect(booking.showEmail, receipt.showEmail);
      expect(booking.showFacebook, receipt.showFacebook);
      expect(booking.showInstagram, receipt.showInstagram);
      expect(booking.closingRemark, 'See you again');
      // A copy to print with, not a saved row.
      expect(booking.updatedAt, isNull);
      // The receipt itself is untouched.
      expect(receipt.documentType, 'receipt');
    });

    test('Edit Templates lists Booking only with Manage Hotel on', () {
      final without = editableTemplateTypes(manageHotel: false);
      final withHotel = editableTemplateTypes(manageHotel: true);
      expect(without, isNot(contains(TemplateDocType.booking)));
      expect(without, hasLength(TemplateDocType.values.length - 1));
      expect(withHotel, TemplateDocType.values);
      expect(withHotel.last, TemplateDocType.booking);
    });

    test('JSON carries the booking type', () {
      final json = _legacy(TemplateDocType.booking).toJson();
      expect(json['document_type'], 'booking');
      expect(DocumentTemplate.fromJson(json).type, TemplateDocType.booking);
    });
  });

  group('normalizedTemplate', () {
    DocumentTemplate base() => _legacy(TemplateDocType.receipt);

    test('a layout the format does not offer becomes its default', () {
      final roll = _legacy(
        TemplateDocType.receipt,
        format: TemplateFormat.roll,
      )..layout = 'compact';
      expect(normalizedTemplate(roll).layout, 'centred');

      final a4 = base()..layout = 'left';
      expect(normalizedTemplate(a4).layout, 'standard');

      final unknown = base()..layout = 'diagonal';
      expect(normalizedTemplate(unknown).layout, 'standard');
    });

    test('offered layouts stay', () {
      for (final layout in a4Layouts) {
        final t = base()..layout = layout.name;
        expect(normalizedTemplate(t).layout, layout.name);
      }
      for (final layout in rollLayouts) {
        final t = _legacy(
          TemplateDocType.receipt,
          format: TemplateFormat.roll,
        )..layout = layout.name;
        expect(normalizedTemplate(t).layout, layout.name);
      }
    });

    test('logo and name never both off', () {
      final t =
          base()
            ..showLogo = false
            ..showName = false;
      final n = normalizedTemplate(t);
      expect(n.showLogo, isFalse);
      expect(n.showName, isTrue);

      final logoOnly =
          base()
            ..showLogo = true
            ..showName = false;
      expect(normalizedTemplate(logoOnly).showName, isFalse);
    });

    test('remark trimmed; blank becomes none', () {
      expect(
        normalizedTemplate(base()..closingRemark = '  Bye  ').closingRemark,
        'Bye',
      );
      expect(
        normalizedTemplate(base()..closingRemark = '   ').closingRemark,
        isNull,
      );
    });

    test('unknown logo size becomes medium', () {
      expect(normalizedTemplate(base()..logoSize = 'huge').logoSize, 'medium');
      expect(normalizedTemplate(base()..logoSize = 'large').logoSize, 'large');
    });
  });

  group('DocumentTemplate', () {
    test('JSON round trip', () {
      final t = _legacy(TemplateDocType.order, format: TemplateFormat.roll)
        ..layout = 'left'
        ..logoSize = 'small'
        ..createdAt = DateTime.utc(2026, 12, 1, 9)
        ..updatedAt = DateTime.utc(2026, 12, 4, 10, 30);
      final json = t.toJson();
      expect(json['shop_id'], 7);
      expect(json['document_type'], 'order');
      expect(json['format'], 'roll');
      expect(json['layout'], 'left');
      expect(json['logo_size'], 'small');
      expect(json['closing_remark'], 'No refund, please');
      expect(json['updated_at'], '2026-12-04T10:30:00.000Z');

      final back = DocumentTemplate.fromJson(json);
      expect(back.sameSettingsAs(t), isTrue);
      expect(back.updatedAt!.toUtc(), t.updatedAt);
      expect(back.createdAt!.toUtc(), t.createdAt);
    });

    test('unset dates are left out so the table defaults apply', () {
      final json = _legacy(TemplateDocType.invoice).toJson();
      expect(json.containsKey('created_at'), isFalse);
      expect(json.containsKey('updated_at'), isFalse);
    });

    test('keys and enum getters', () {
      expect(
        DocumentTemplate.keyOf(7, TemplateDocType.docket, TemplateFormat.roll),
        '7:docket:roll',
      );
      final t = _legacy(TemplateDocType.docket, format: TemplateFormat.roll);
      expect(t.templateKey, '7:docket:roll');
      expect(t.type, TemplateDocType.docket);
      expect(t.templateFormat, TemplateFormat.roll);
      expect(t.templateLayout, TemplateLayout.centred);
      expect(t.templateLogoSize, TemplateLogoSize.medium);
    });

    test('sameSettingsAs ignores dates, not settings', () {
      final a = _legacy(TemplateDocType.invoice);
      final b = a.copyWith(updatedAt: DateTime(2030));
      expect(a.sameSettingsAs(b), isTrue);
      expect(a.sameSettingsAs(b.copyWith(showPhone: !a.showPhone)), isFalse);
      expect(
        a.sameSettingsAs(b.copyWith(clearClosingRemark: true)),
        isFalse,
      );
    });
  });
}
