import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/providers/shop_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 3: the one mapper from a service to the TempProductClass
// snapshot a cart line carries. Totals, cost, discount and VAT come
// from the existing TempCartItem methods.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  void vatOn(bool on) => ShopProvider().userShops.first.applyVAT = on;
  tearDown(() => vatOn(false));

  group('snapshot', () {
    test('a unit-based service: not managed, one unit, fixed uuids', () {
      final product = serviceCartProduct(
        consultation(departments: const ['dept-a', 'dept-b']),
      );
      expect(product.uuid, consultUuid);
      expect(product.name, 'Consultation');
      expect(product.isManaged, isFalse);
      expect(product.quantity, isNull);
      expect(product.quantityType, 1);
      expect(product.manageSalesWastage, isFalse);
      expect(product.wholeSalePrice, isNull);
      expect(product.discount, isNull);
      expect(product.unit, 'Hour');
      expect(product.unitsList!.single.name, 'Hour');
      expect(product.unitsList!.single.conversion, 1);
      expect(product.unitsList!.single.isPrimary, isTrue);
      expect(product.unitsList!.single.uuid, serviceUnitUuid(consultUuid));
      expect(product.pricesList!.single.uuid, servicePriceUuid(consultUuid));
      expect(product.pricesList!.single.priceValue, 5000);
      expect(product.costPrice, 2000);
      expect(product.sellingPrice, 5000);
      expect(product.categories, ['cat-svc']);
      expect(product.departmentUuids, ['dept-a', 'dept-b']);
      expect(product.departmentUuid, 'dept-a');
      expect(product.setCustomPrice, isFalse);
      // The lists are stable: no fresh uuids on each read.
      expect(
        product.getPricesList().map((p) => p.uuid).toList(),
        product.getPricesList().map((p) => p.uuid).toList(),
      );
      expect(product.getPricesList().map((p) => p.uuid), [
        servicePriceUuid(consultUuid),
      ]);
      expect(product.getUnitsList().map((u) => u.uuid), [
        serviceUnitUuid(consultUuid),
      ]);
    });

    test('a fixed-price service is sold per "Service"', () {
      final product = serviceCartProduct(closedService());
      expect(product.unit, 'Service');
      expect(product.departmentUuid, isNull);
      expect(product.departmentUuids, isEmpty);
    });

    test('multiple prices keep their uuids; Custom allows a custom price',
        () {
      final wash = serviceCartProduct(carWash());
      expect(wash.pricesList!.map((p) => p.uuid), [
        'wash-standard',
        'wash-express',
      ]);
      expect(wash.sellingPrice, 3000);
      expect(serviceCartProduct(repair()).setCustomPrice, isTrue);
    });

    test('ServiceModel.toTempProduct uses the same mapper', () {
      final service = consultation();
      final viaModel = service.toTempProduct();
      final viaMapper = serviceCartProduct(service);
      expect(viaModel.uuid, viaMapper.uuid);
      expect(viaModel.unit, viaMapper.unit);
      expect(viaModel.isManaged, isFalse);
      expect(
        viaModel.pricesList!.map((p) => p.uuid),
        viaMapper.pricesList!.map((p) => p.uuid),
      );
    });
  });

  group('a 2.5-hour line through the TempCartItem methods', () {
    test('total, cost and revenue (VAT off)', () {
      final line = serviceCartLine(service: consultation(), quantity: 2.5);
      expect(line.serviceUuid, consultUuid);
      expect(line.itemUuid, consultUuid);
      expect(line.isServiceLine, isTrue);
      expect(line.addToStock, isFalse);
      expect(line.priceUuid, servicePriceUuid(consultUuid));
      expect(line.unitUuid, serviceUnitUuid(consultUuid));
      expect(line.getStockQuantity(), 2.5);
      expect(line.totalCost(), 12500);
      expect(line.costPrice(), 5000);
      expect(line.discountCost(), 0);
      expect(line.revenue(), 12500);
    });

    test('a percentage and an amount discount', () {
      final percent = serviceCartLine(
        service: consultation(),
        quantity: 2.5,
        discount: 10,
      );
      expect(percent.discountCost(), 1250);
      expect(percent.revenue(), 11250);
      final amount = serviceCartLine(
        service: consultation(),
        quantity: 2.5,
        fixedDiscount: 500,
      );
      expect(amount.discountCost(), 500);
      expect(amount.revenue(), 12000);
    });

    test('VAT on adds the shop VAT to the net amount', () {
      vatOn(true);
      final line = serviceCartLine(
        service: consultation(),
        quantity: 2.5,
        discount: 10,
      );
      expect(line.revenue(), closeTo(11250 * (1 + vat / 100), 1e-6));
    });

    test('the chosen price of a multi-price service', () {
      final express = serviceCartLine(
        service: carWash(),
        quantity: 2,
        priceUuid: 'wash-express',
      );
      expect(express.totalCost(), 9000);
      final standard = serviceCartLine(service: carWash(), quantity: 2);
      expect(standard.priceUuid, 'wash-standard');
      expect(standard.totalCost(), 6000);
      expect(standard.costPrice(), 2000);
    });

    test('a custom price is per unit', () {
      final line = serviceCartLine(
        service: consultation(),
        quantity: 2.5,
        customPrice: 6000,
      );
      expect(line.setCustomPrice, isTrue);
      expect(line.totalCost(), 15000);
      final custom = serviceCartLine(
        service: repair(),
        quantity: 1,
        customPrice: 7000,
      );
      expect(custom.revenue(), 7000);
    });
  });

  group('status', () {
    TempProductSaleRecord saved(String lineUuid, String? status) {
      final record = sales
          .buildSaleRecords(
            cartItems: [
              serviceCartLine(
                service: consultation(),
                quantity: 1,
                uuid: lineUuid,
              ),
            ],
            createdAt: DateTime.utc(2026),
            shopId: 1,
            staffId: 'staff-a',
            staffName: 'Ada',
            customerUuid: null,
            customerName: null,
            departmentName: null,
            departmentUuid: null,
          )
          .single;
      return record.copy(serviceStatus: status);
    }

    test('a new line starts at the starting status', () {
      expect(serviceStartingStatus(consultUuid), 'pending');
      expect(
        serviceLineStatus(serviceUuid: consultUuid, lineUuid: 'new'),
        'pending',
      );
    });

    test('a saved line keeps its status', () {
      expect(
        serviceLineStatus(
          serviceUuid: consultUuid,
          lineUuid: 'kept',
          previousLines: [saved('kept', 'completed')],
        ),
        'completed',
      );
      // A different line uuid is a new line.
      expect(
        serviceLineStatus(
          serviceUuid: consultUuid,
          lineUuid: 'other',
          previousLines: [saved('kept', 'completed')],
        ),
        'pending',
      );
    });

    test('an item line, an unknown service and a service with no sale '
        'statuses have none', () {
      expect(serviceLineStatus(serviceUuid: null, lineUuid: 'x'), isNull);
      expect(serviceStartingStatus('svc-deleted'), isNull);
      expect(serviceStartingStatus(washUuid), isNull);
    });
  });

  test('a line whose service was deleted is rebuilt from the saved line', () {
    final product = serviceLineProduct(
      serviceUuid: 'svc-deleted',
      name: 'Old Massage',
      shopId: 1,
      unit: 'Hour',
      unitUuid: 'svc-unit-svc-deleted',
      units: null,
      priceUuid: 'svc-price-svc-deleted',
      prices: [
        standardWash.copyWith(uuid: 'svc-price-svc-deleted', priceValue: 8000),
      ],
      costPerUnit: 1500,
      setCustomPrice: false,
    );
    expect(product.uuid, 'svc-deleted');
    expect(product.isManaged, isFalse);
    expect(product.unit, 'Hour');
    expect(product.unitsList!.single.uuid, 'svc-unit-svc-deleted');
    expect(product.costPrice, 1500);
    expect(product.sellingPrice, 8000);
  });
}
