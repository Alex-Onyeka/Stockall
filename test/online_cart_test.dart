import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/online_cart/online_cart.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';

void main() {
  group('OnlineCart & TempCart serialization', () {
    test('TempCart toJson/fromJson and OnlineCart round-trip preserve fields', () {
      final cart = TempCart(
        id: 'cart-123',
        cartItems: [],
        tempCartItems: null,
        staffId: 'staff-1',
        staffName: 'Alice Smith',
        departmentUuid: 'dept-bar',
        departmentName: 'Bar',
        cartName: 'Table 4',
        selectedCustomer: 'cust-9',
        selectedCustomerName: 'John Doe',
        discount: 10.0,
        fixedDiscount: null,
        customDate: DateTime(2026, 12, 9, 10, 30),
        hasPrintedDocket: false,
        subStaffName: null,
        timeOfDay: const TimeOfDay(hour: 14, minute: 15),
        comment: 'VIP table',
        cartItemTypeIndex: 1,
        orderUuidEdit: null,
      );

      final online = OnlineCart.fromTempCart(cart, shopId: 77);
      final decoded = OnlineCart.fromJson(online.toJson());

      expect(decoded.uuid, 'cart-123');
      expect(decoded.shopId, 77);
      expect(decoded.departmentUuid, 'dept-bar');
      expect(decoded.departmentName, 'Bar');
      expect(decoded.staffId, 'staff-1');
      expect(decoded.staffName, 'Alice Smith');
      expect(decoded.cartName, 'Table 4');

      final restored = decoded.toTempCart();
      expect(restored.id, 'cart-123');
      expect(restored.selectedCustomerName, 'John Doe');
      expect(restored.discount, 10.0);
      expect(restored.comment, 'VIP table');
      expect(restored.timeOfDay?.hour, 14);
      expect(restored.timeOfDay?.minute, 15);
    });
  });
}
