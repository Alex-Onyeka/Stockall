import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/services/documents/document_mappers.dart';

void main() {
  group('cartVat', () {
    test('returns 0 when rate is null or zero', () {
      expect(
        cartVat(subtotal: 1000, lineDiscounts: const [100], rate: null),
        0,
      );
      expect(
        cartVat(subtotal: 1000, lineDiscounts: const [100], rate: 0),
        0,
      );
    });

    test('subtracts item discounts when no document discount is present', () {
      // Subtotal 1000, item discount 200 -> taxable 800, 7.5% VAT = 60
      expect(
        cartVat(
          subtotal: 1000,
          lineDiscounts: const [150, 50],
          docDiscount: 0,
          rate: 7.5,
        ),
        60.0,
      );
    });

    test('uses document discount when present instead of item discounts', () {
      // Subtotal 1000, general discount 100 -> taxable 900, 10% VAT = 90
      expect(
        cartVat(
          subtotal: 1000,
          lineDiscounts: const [50],
          docDiscount: 100,
          rate: 10.0,
        ),
        90.0,
      );
    });

    test('clamps taxable base at 0 when discount exceeds subtotal', () {
      expect(
        cartVat(
          subtotal: 500,
          lineDiscounts: const [],
          docDiscount: 800,
          rate: 7.5,
        ),
        0.0,
      );
    });
  });

  group('TempInvoice.getVATInvoice', () {
    test('computes VAT on post-discount subtotal', () {
      final inv = TempInvoice(
        createdAt: DateTime(2026, 12, 8),
        shopId: 1,
        staffId: 's1',
        staffName: 'Staff',
        paymentMethod: 'Cash',
        bank: 0,
        cashAlt: 0,
        departmentName: 'Main',
        departmentUuidNew: 'd1',
        cartName: 'Cart 1',
        subStaffName: '',
        comment: '',
        originalCost: 1000,
        generalDiscount: 10, // 10% -> 100 discount
        vat: 7.5,
      );
      // (1000 - 100) * 7.5% = 67.5
      expect(inv.getVATInvoice(), 67.5);
    });
  });
}
