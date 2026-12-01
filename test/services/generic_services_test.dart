import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/manage_services/manage_services_local.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/providers/services_provider.dart';

void main() {
  group('Generic Services Pricing Configuration', () {
    test('Fixed pricing uses predefined price', () {
      const config = ServicePricingConfig.fixed(price: 5000);
      expect(config.method, ServicePricingMethod.fixed);
      expect(config.isValid, isTrue);
      expect(config.calculateTotal(), 5000);
      expect(config.calculateTotal(quantity: 3), 5000);
    });

    test('Unit-based pricing calculates Quantity x Unit Price for any unit', () {
      const kmConfig = ServicePricingConfig.unitBased(
        unitName: 'KM',
        unitPrice: 5000,
      );
      expect(kmConfig.method, ServicePricingMethod.unitBased);
      expect(kmConfig.isValid, isTrue);
      expect(kmConfig.calculateTotal(quantity: 3), 15000);

      const hourConfig = ServicePricingConfig.unitBased(
        unitName: 'Hour',
        unitPrice: 5000,
      );
      expect(hourConfig.calculateTotal(quantity: 4), 20000);

      const customUnitConfig = ServicePricingConfig.unitBased(
        unitName: 'Carton',
        unitPrice: 1250,
      );
      expect(customUnitConfig.isValid, isTrue);
      expect(customUnitConfig.calculateTotal(quantity: 2.5), 3125);

      const invalidUnitConfig = ServicePricingConfig.unitBased(
        unitName: '   ',
        unitPrice: 1000,
      );
      expect(invalidUnitConfig.isValid, isFalse);
    });

    test('Custom pricing uses manually supplied transaction price', () {
      const config = ServicePricingConfig.custom();
      expect(config.method, ServicePricingMethod.custom);
      expect(config.isValid, isTrue);
      expect(config.calculateTotal(customPrice: 42000), 42000);
    });

    test('ServiceModel JSON round-trip preserves pricing configuration', () {
      final now = DateTime.utc(2026, 11, 29, 10, 0);
      final service = ServiceModel(
        uuid: 'svc-1',
        shopId: 101,
        name: 'Express Delivery',
        description: 'Same day courier',
        categories: const ['cat-logistics'],
        createdAt: now,
        updatedAt: now,
      );
      service.applyPricingConfig(
        const ServicePricingConfig.unitBased(
          unitName: 'KM',
          unitPrice: 5000,
        ),
      );

      final json = service.toJson();
      expect(json['pricing_method'], 'unit_based');
      expect(json['unit_name'], 'KM');
      expect(json['unit_price'], 5000);

      final decoded = ServiceModel.fromJson(json);
      expect(decoded.pricingConfig.method, ServicePricingMethod.unitBased);
      expect(decoded.pricingConfig.unitName, 'KM');
      expect(decoded.pricingConfig.unitPrice, 5000);
      expect(decoded.calculatePrice(quantity: 3), 15000);
    });

    test('ServiceModel supports setCustomPrice, useMultiplePrices, pricesList, and effectivePrice', () {
      final now = DateTime.utc(2026, 11, 30, 8, 0);
      final prices = [
        ProductPricesClass(
          uuid: 'p1',
          shopId: 101,
          itemUuid: 'svc-barber',
          priceValue: 5000,
          isPrimary: false,
          name: 'Basic',
        ),
        ProductPricesClass(
          uuid: 'p2',
          shopId: 101,
          itemUuid: 'svc-barber',
          priceValue: 6000,
          isPrimary: true,
          name: 'Standard',
        ),
        ProductPricesClass(
          uuid: 'p3',
          shopId: 101,
          itemUuid: 'svc-barber',
          priceValue: 7000,
          isPrimary: false,
          name: 'VIP',
        ),
      ];
      final service = ServiceModel(
        uuid: 'svc-barber',
        shopId: 101,
        name: 'Haircut',
        price: 5000,
        setCustomPrice: true,
        useMultiplePrices: true,
        pricesList: prices,
        createdAt: now,
        updatedAt: now,
      );

      expect(service.effectivePrice, 6000);
      final tempProduct = service.toTempProduct();
      expect(tempProduct.sellingPrice, 6000);
      expect(tempProduct.setCustomPrice, isTrue);
      expect(tempProduct.pricesList.length, 3);

      final json = service.toJson();
      expect(json['set_custom_price'], isTrue);
      expect(json['use_multiple_prices'], isTrue);
      expect((json['prices_list'] as List).length, 3);

      final decoded = ServiceModel.fromJson(json);
      expect(decoded.setCustomPrice, isTrue);
      expect(decoded.useMultiplePrices, isTrue);
      expect(decoded.pricesList?.length, 3);
      expect(decoded.effectivePrice, 6000);
    });

    test('Legacy pricing_type (hourly/daily) maps cleanly to unitBased', () {
      final hourlyJson = {
        'uuid': 'svc-legacy-1',
        'shop_id': 1,
        'name': 'Room Rental',
        'price': 5000,
        'pricing_type': 1,
        'created_at': '2026-11-29T10:00:00Z',
        'updated_at': '2026-11-29T10:00:00Z',
      };
      final hourly = ServiceModel.fromJson(hourlyJson);
      expect(hourly.pricingConfig.method, ServicePricingMethod.unitBased);
      expect(hourly.pricingConfig.unitName, 'Hour');
      expect(hourly.calculatePrice(quantity: 4), 20000);

      final dailyJson = {
        ...hourlyJson,
        'uuid': 'svc-legacy-2',
        'pricing_type': 2,
        'price': 25000,
      };
      final daily = ServiceModel.fromJson(dailyJson);
      expect(daily.pricingConfig.method, ServicePricingMethod.unitBased);
      expect(daily.pricingConfig.unitName, 'Day');
      expect(daily.calculatePrice(quantity: 3), 75000);
    });
  });

  group('Generic Services Staff Assignment', () {
    final provider = ServicesProvider();
    final currentUser = TempUserClass(
      userId: 'user-uuid-current',
      password: '',
      name: 'Ada',
      lastName: 'Obi',
      email: 'ada@example.com',
      role: 'owner',
      departmentUuids: const [],
      access: const [],
    );
    final otherUser = TempUserClass(
      userId: 'user-uuid-other',
      password: '',
      name: 'Chidi',
      lastName: 'Eze',
      email: 'chidi@example.com',
      role: 'staff',
      departmentUuids: const [],
      access: const [],
    );
    final subStaff = TempSubStaff(
      uuid: 'substaff-uuid-1',
      phone: '08000000000',
      createdAt: DateTime.utc(2026, 11, 1),
      shopId: 101,
      staffName: 'Tunde Stylist',
      departmentName: 'Salon',
      departmentUuid: 'dept-1',
    );

    test('Assigns Real User and preserves user_id distinction', () {
      final assignment = provider.resolveStaffAssignment(
        staffType: ServiceStaffType.realUser,
        userId: otherUser.userId,
        usersOverride: [currentUser, otherUser],
        subStaffOverride: [subStaff],
        currentUserOverride: currentUser,
      );

      expect(assignment, isNotNull);
      expect(assignment!.isRealUser, isTrue);
      expect(assignment.isSubStaff, isFalse);
      expect(assignment.userId, 'user-uuid-other');
      expect(assignment.subStaffUuid, isNull);
      expect(assignment.staffName, 'Chidi Eze');
    });

    test('Assigns Sub-Staff and preserves sub_staff_uuid distinction', () {
      final assignment = provider.resolveStaffAssignment(
        staffType: ServiceStaffType.subStaff,
        subStaffUuid: subStaff.uuid,
        usersOverride: [currentUser, otherUser],
        subStaffOverride: [subStaff],
        currentUserOverride: currentUser,
      );

      expect(assignment, isNotNull);
      expect(assignment!.isSubStaff, isTrue);
      expect(assignment.isRealUser, isFalse);
      expect(assignment.subStaffUuid, 'substaff-uuid-1');
      expect(assignment.userId, isNull);
      expect(assignment.staffName, 'Tunde Stylist');
    });

    test('Defaults to currently logged-in user when no staff is selected', () {
      final assignment = provider.resolveStaffAssignment(
        currentUserOverride: currentUser,
        usersOverride: [currentUser, otherUser],
        subStaffOverride: [subStaff],
      );

      expect(assignment, isNotNull);
      expect(assignment!.isRealUser, isTrue);
      expect(assignment.userId, 'user-uuid-current');
      expect(assignment.subStaffUuid, isNull);
      expect(assignment.staffName, 'Ada Obi');
    });
  });

  group('Generic Services Status Separation & Scheduling', () {
    test('Service catalogue status and transaction status remain distinct', () {
      final now = DateTime.utc(2026, 11, 29, 10, 0);
      final service = ServiceModel(
        uuid: 'svc-hotel-1',
        shopId: 101,
        name: 'Deluxe Room',
        enableScheduling: true,
        status: ServiceStatus.available.value,
        createdAt: now,
        updatedAt: now,
      );

      expect(service.serviceStatusEnum, ServiceStatus.available);
      // Attempting to assign a transaction status to catalogue falls back safely
      service.serviceStatusEnum = ServiceStatus.booked;
      expect(service.serviceStatusEnum, ServiceStatus.available);

      service.serviceStatusEnum = ServiceStatus.unavailable;
      expect(service.serviceStatusEnum, ServiceStatus.unavailable);
      expect(service.isActive, isFalse);

      final start = DateTime.utc(2026, 12, 5, 14, 0);
      final end = DateTime.utc(2026, 12, 8, 12, 0);
      final record = ServiceRecordModel(
        uuid: 'rec-1',
        shopId: 101,
        createdAt: now,
        updatedAt: now,
        transactionStatus: ServiceStatus.booked.value,
        scheduledStart: start,
        scheduledEnd: end,
      );

      expect(record.transactionStatusEnum, ServiceStatus.booked);
      expect(record.hasSchedule, isTrue);
      expect(record.scheduledStart, start);
      expect(record.scheduledEnd, end);

      // Attempting to assign catalogue status to transaction falls back safely
      record.transactionStatusEnum = ServiceStatus.available;
      expect(record.transactionStatusEnum, ServiceStatus.booked);

      record.transactionStatusEnum = ServiceStatus.inProgress;
      expect(record.transactionStatusEnum, ServiceStatus.inProgress);

      final decoded = ServiceRecordModel.fromJson(record.toJson());
      expect(decoded.transactionStatusEnum, ServiceStatus.inProgress);
      expect(decoded.scheduledStart, start);
      expect(decoded.scheduledEnd, end);
    });

    test('Local status catalog provides colors and per-service allowed statuses', () {
      expect(ServiceStatusCatalog.booked.colorValue, 0xFF2E7D32);
      expect(ServiceStatusCatalog.cancelled.colorValue, 0xFFD32F2F);
      expect(ServiceStatusCatalog.unavailable.colorValue, 0xFF757575);
      expect(ServiceStatusCatalog.enRoute.label, 'En-Route');
      expect(ServiceStatusCatalog.processing.label, 'Processing');
      expect(ServiceStatusCatalog.delivered.label, 'Delivered');

      final now = DateTime.utc(2026, 11, 29, 10, 0);
      final deliveryService = ServiceModel(
        uuid: 'svc-delivery-1',
        shopId: 101,
        name: 'Same-Day Delivery',
        createdAt: now,
        updatedAt: now,
      );
      deliveryService.allowedStatuses = [
        ServiceStatusCatalog.processing,
        ServiceStatusCatalog.enRoute,
        ServiceStatusCatalog.delivered,
        ServiceStatusCatalog.cancelled,
        ServiceStatusDefinition.custom(
          label: 'At Hub',
          colorValue: 0xFF6D4C41,
        ),
      ];

      expect(deliveryService.supportsStatus('en_route'), isTrue);
      expect(deliveryService.supportsStatus('at_hub'), isTrue);
      expect(deliveryService.supportsStatus('booked'), isFalse);

      final roundTripped = ServiceModel.fromJson(deliveryService.toJson());
      expect(roundTripped.allowedStatuses.length, 5);
      expect(
        roundTripped.getStatusDefinition('at_hub')?.colorValue,
        0xFF6D4C41,
      );

      final record = ServiceRecordModel(
        uuid: 'rec-del-1',
        shopId: 101,
        createdAt: now,
        updatedAt: now,
      );
      expect(record.setTransactionStatusKey('available'), isFalse);
      expect(record.setTransactionStatusKey('en_route'), isTrue);
      expect(record.transactionStatus, 'en_route');
      expect(record.transactionStatusDefinition.label, 'En-Route');
      expect(record.transactionStatusDefinition.colorValue, 0xFF1E88E5);
    });
  });

  group('Hive Serialization Compatibility', () {
    late Directory tempDir;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('stockall_services_hive_');
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(ManageServicesLocalAdapter().typeId)) {
        Hive.registerAdapter(ManageServicesLocalAdapter());
      }
      if (!Hive.isAdapterRegistered(ServiceModelAdapter().typeId)) {
        Hive.registerAdapter(ServiceModelAdapter());
      }
      if (!Hive.isAdapterRegistered(ServiceRecordModelAdapter().typeId)) {
        Hive.registerAdapter(ServiceRecordModelAdapter());
      }
      if (!Hive.isAdapterRegistered(ProductPricesClassAdapter().typeId)) {
        Hive.registerAdapter(ProductPricesClassAdapter());
      }
    });

    tearDownAll(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Persists and reads ServiceModel, ServiceRecordModel, and ManageServicesLocal', () async {
      final manageBox =
          await Hive.openBox<ManageServicesLocal>('test_manage_services');
      final servicesBox = await Hive.openBox<ServiceModel>('test_services');
      final recordsBox =
          await Hive.openBox<ServiceRecordModel>('test_service_records');

      await manageBox.put('cfg', ManageServicesLocal(uuid: 'cfg', isOn: true));
      expect(manageBox.get('cfg')?.isOn, isTrue);

      final now = DateTime.utc(2026, 11, 29, 10, 0);
      final svc = ServiceModel(
        uuid: 'svc-hive-1',
        shopId: 55,
        name: 'Home Cleaning',
        description: 'Deep clean',
        enableScheduling: true,
        status: ServiceStatus.available.value,
        pricingMethod: ServicePricingMethod.unitBased.value,
        unitName: 'Sqm',
        unitPrice: 250.0,
        price: 250.0,
        setCustomPrice: true,
        useMultiplePrices: true,
        pricesList: [
          ProductPricesClass(
            uuid: 'hp-1',
            shopId: 55,
            itemUuid: 'svc-hive-1',
            priceValue: 250.0,
            isPrimary: true,
            name: 'Standard',
          ),
          ProductPricesClass(
            uuid: 'hp-2',
            shopId: 55,
            itemUuid: 'svc-hive-1',
            priceValue: 400.0,
            isPrimary: false,
            name: 'Deep',
          ),
        ],
        categories: const ['cat-1'],
        departmentUuids: const ['dept-1'],
        createdAt: now,
        updatedAt: now,
      );
      await servicesBox.put(svc.uuid, svc);

      final readSvc = servicesBox.get(svc.uuid);
      expect(readSvc, isNotNull);
      expect(readSvc!.pricingConfig.method, ServicePricingMethod.unitBased);
      expect(readSvc.pricingConfig.unitName, 'Sqm');
      expect(readSvc.pricingConfig.unitPrice, 250.0);
      expect(readSvc.setCustomPrice, isTrue);
      expect(readSvc.useMultiplePrices, isTrue);
      expect(readSvc.pricesList?.length, 2);
      expect(readSvc.effectivePrice, 250.0);
      expect(readSvc.enableScheduling, isTrue);
      expect(readSvc.categories, ['cat-1']);
      expect(readSvc.effectiveDepartmentUuids, ['dept-1']);
      expect(readSvc.serviceStatusEnum, ServiceStatus.available);

      final rec = ServiceRecordModel(
        uuid: 'rec-hive-1',
        shopId: 55,
        createdAt: now,
        updatedAt: now,
        transactionStatus: ServiceStatus.booked.value,
        scheduledStart: DateTime.utc(2026, 12, 10, 10, 0),
        scheduledEnd: DateTime.utc(2026, 12, 10, 12, 0),
        assignedStaffType: ServiceStaffType.subStaff.value,
        assignedSubStaffUuid: 'sub-99',
        assignedStaffName: 'Bola',
        totalAmount: 10000,
      );
      await recordsBox.put(rec.uuid, rec);

      final readRec = recordsBox.get(rec.uuid);
      expect(readRec, isNotNull);
      expect(readRec!.transactionStatusEnum, ServiceStatus.booked);
      expect(readRec.scheduledStart, DateTime.utc(2026, 12, 10, 10, 0));
      expect(readRec.scheduledEnd, DateTime.utc(2026, 12, 10, 12, 0));
      expect(readRec.staffAssignment?.subStaffUuid, 'sub-99');
    });
  });
}
