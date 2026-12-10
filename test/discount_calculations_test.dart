import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';

TempProductClass _makeProduct({double? discount, double price = 1000}) {
  return TempProductClass(
    uuid: 'p1',
    name: 'Widget',
    unit: 'pcs',
    isRefundable: false,
    costPrice: 500,
    sellingPrice: price,
    discount: discount,
    shopId: 1,
    setCustomPrice: false,
    departmentName: 'Main',
    departmentUuid: 'd1',
    isManaged: true,
    groupUnit: 'pack',
    qttyPerGroup: 1,
    wholeSalePrice: 0,
    storageUuid: null,
    categories: const [],
    useGroupUnit: false,
    unitsList: const [],
    pricesList: const [],
    widthDimension: null,
    heightDimension: null,
    manageSalesWastage: false,
  );
}

TempCartItem _makeCartItem({
  required TempProductClass product,
  double quantity = 2,
  double? discount,
  double? fixedDiscount,
}) {
  return TempCartItem(
    item: product,
    itemUuid: product.uuid ?? 'p1',
    quantity: quantity,
    discount: discount,
    fixedDiscount: fixedDiscount,
    customPrice: (product.sellingPrice ?? 0) * quantity,
    addToStock: false,
    setTotalPrice: true,
    useWholeSalePrice: false,
    useGroupQuantity: false,
    qttyPerGroup: 1,
    isVoid: false,
    uuid: 'ci-1',
    unitUuid: '',
    priceUuid: '',
    widthDimension: null,
    heightDimension: null,
    quantityType: 1,
    manageSalesWastage: false,
    isPercentageWastage: false,
    wastageAmount: 0,
  );
}

void main() {
  group('TempCartItem.discountCost', () {
    test('clamps fixed discount to item totalCost', () {
      final item = _makeCartItem(
        product: _makeProduct(price: 500),
        quantity: 2, // totalCost = 1000
        fixedDiscount: 1500,
      );
      expect(item.discountCost(), 1000.0);
    });

    test('clamps negative fixed discount to 0', () {
      final item = _makeCartItem(
        product: _makeProduct(price: 500),
        quantity: 2,
        fixedDiscount: -50,
      );
      expect(item.discountCost(), 0.0);
    });

    test('clamps percentage discount to 0..100', () {
      final over = _makeCartItem(
        product: _makeProduct(price: 500),
        quantity: 2,
        discount: 120,
      );
      expect(over.discountCost(), 1000.0);

      final fallback = _makeCartItem(
        product: _makeProduct(price: 500, discount: 10),
        quantity: 2,
      );
      expect(fallback.discountCost(), 100.0);
    });
  });

  group('TempInvoice.getDiscountAmountForInvoice', () {
    test('clamps fixed and percentage discounts to subtotal', () {
      final fixedOver = TempInvoice(
        createdAt: DateTime(2026, 12, 8),
        shopId: 1,
        staffId: 's1',
        staffName: 'Staff',
        paymentMethod: 'Cash',
        bank: 0,
        cashAlt: 0,
        departmentName: 'Main',
        departmentUuidNew: 'd1',
        cartName: 'Cart',
        subStaffName: '',
        comment: '',
        originalCost: 800,
        fixedDiscount: 1200,
      );
      expect(fixedOver.getDiscountAmountForInvoice(), 800.0);

      final pctOver = TempInvoice(
        createdAt: DateTime(2026, 12, 8),
        shopId: 1,
        staffId: 's1',
        staffName: 'Staff',
        paymentMethod: 'Cash',
        bank: 0,
        cashAlt: 0,
        departmentName: 'Main',
        departmentUuidNew: 'd1',
        cartName: 'Cart',
        subStaffName: '',
        comment: '',
        originalCost: 800,
        generalDiscount: 150,
      );
      expect(pctOver.getDiscountAmountForInvoice(), 800.0);
    });
  });

  group('bookingPriceOf', () {
    test('clamps room percentage and fixed discounts safely', () {
      final pctBooking = BookingRecord(
        uuid: 'b1',
        shopId: 1,
        roomUuid: 'r1',
        roomName: 'Room 101',
        start: DateTime(2026, 12, 8, 14),
        end: DateTime(2026, 12, 9, 12),
        bookingType: BookingType.fullTime,
        billedHours: 22,
        subtotal: 20000,
        discount: 120,
        discountType: BookingDiscountType.percentage,
        amount: 0,
        createdAt: DateTime(2026, 12, 8),
      );
      expect(bookingPriceOf(pctBooking).discountAmount, 20000.0);

      final fixedBooking = pctBooking.copyWith(
        discount: 25000,
        discountType: BookingDiscountType.fixed,
      );
      expect(bookingPriceOf(fixedBooking).discountAmount, 20000.0);

      final negBooking = pctBooking.copyWith(
        discount: -500,
        discountType: BookingDiscountType.fixed,
      );
      expect(bookingPriceOf(negBooking).discountAmount, 0.0);
    });
  });
}
