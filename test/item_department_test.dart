import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_item_history/item_history.dart';
import 'package:stockall/classes/temp_item_history/item_history_event_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/unsynced/deleted_products/deleted_products.dart';
import 'package:stockall/classes/temp_product_class/unsynced/updated/updated_products.dart';
import 'package:stockall/classes/temp_production_folder/temp_material_class/material_class.dart';
import 'package:stockall/classes/temp_production_folder/temp_production_items/production_item.dart';
import 'package:stockall/helpers/item_department.dart';
import 'package:stockall/local_database/department_current/current_department_func.dart';
import 'package:stockall/local_database/department_func/departments_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/created_products/created_product_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/deleted_products/deleted_products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/updated_products/updated_products_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/services/product_linking_helper.dart';

import 'hotel_audit/hotel_audit_harness.dart';

// The department of a new item (ItemDepartment): the selected one, or
// none. Here: the rule itself, the provider calls that make items
// (copies to departments, transfers) and the sync that used to clear
// an open form. The forms are in item_department_forms_test.dart.

const _connectivity = MethodChannel('dev.fluttercommunity.plus/connectivity');

final requests = <http.Request>[];

void goOnline() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_connectivity, (_) async => ['wifi']);
  addTearDown(goOffline);
}

void goOffline() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        _connectivity,
        (_) async => throw PlatformException(code: 'offline'),
      );
  ConnectivityProvider().isConnected = false;
}

Future<void> waitForSync() async {
  for (var i = 0; i < 200 && returnData().isSyncing; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  expect(returnData().isSyncing, isFalse);
}

TempProductClass product(String uuid, {DepartmentClass? department}) =>
    TempProductClass(
      // The event log shows the first 5 characters.
      uuid: 'a1b2c3d4-$uuid',
      name: 'Item $uuid',
      shopId: auditShopId,
      unit: 'Each',
      isRefundable: false,
      costPrice: 300,
      sellingPrice: 500,
      quantity: 50,
      setCustomPrice: false,
      departmentName: department?.name,
      departmentUuid: department?.uuid,
      departmentUuids: [if (department != null) department.uuid],
      isManaged: true,
      groupUnit: null,
      qttyPerGroup: null,
      wholeSalePrice: null,
      storageUuid: null,
      categories: [],
      useGroupUnit: false,
      unitsList: [],
      pricesList: [],
      widthDimension: null,
      heightDimension: null,
      manageSalesWastage: false,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

void main() {
  setUpAll(() async {
    await setUpHotelAudit(
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response(
          '[]',
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    goOffline();
    for (final department in allDepartments) {
      await DepartmentsFunc().createDepartment(department);
    }
  });
  tearDownAll(tearDownHotelAudit);

  // Each test starts as the owner, with the Bar selected.
  setUp(() async {
    useShop(auditShop());
    await loginAs(AuditRole.owner, department: bar);
  });

  void expectNone(ItemDepartment department) {
    expect(department.uuid, isNull);
    expect(department.name, isNull);
    expect(department.uuids, isEmpty);
  }

  void expectIs(ItemDepartment department, DepartmentClass expected) {
    expect(department.uuid, expected.uuid);
    expect(department.name, expected.name);
    expect(department.uuids, [expected.uuid]);
  }

  group('current', () {
    test('the selected department', () {
      expectIs(ItemDepartment.current(), bar);
    });

    test('none for All departments', () async {
      await CurrentDepartmentFunc().clearCurrentDepartment();
      expectNone(ItemDepartment.current());
    });

    test('none when departments are off', () {
      useShop(auditShop(manageDepartments: false));
      expectNone(ItemDepartment.current());
    });

    test('none for staff in no department', () async {
      await loginAs(AuditRole.waiter);
      expectNone(ItemDepartment.current());
    });

    test('staff in one department use it', () async {
      await loginAs(AuditRole.waiter, department: kitchen);
      expectIs(ItemDepartment.current(), kitchen);
    });

    test('a renamed department gives its new name', () {
      DepartmentProvider().departments = [
        DepartmentClass(
          uuid: bar.uuid,
          createdAt: bar.createdAt,
          shopId: auditShopId,
          name: 'Rooftop Bar',
        ),
      ];
      expect(ItemDepartment.current().uuid, bar.uuid);
      expect(ItemDepartment.current().name, 'Rooftop Bar');
    });
  });

  group('picked', () {
    test('the picked departments, the first as primary', () {
      final department = ItemDepartment.picked([kitchen.uuid, laundry.uuid]);
      expect(department.uuid, kitchen.uuid);
      expect(department.name, kitchen.name);
      expect(department.uuids, [kitchen.uuid, laundry.uuid]);
    });

    test('a cleared picker stays empty', () {
      expectNone(ItemDepartment.picked([]));
      expectNone(ItemDepartment.pickedOne(null));
    });

    test('a deleted department is dropped', () {
      expectIs(ItemDepartment.picked(['deleted', kitchen.uuid]), kitchen);
    });

    test('only deleted departments: the selected one', () {
      expectIs(ItemDepartment.picked(['deleted']), bar);
      expectIs(ItemDepartment.pickedOne('deleted'), bar);
    });

    test('only deleted departments and none selected: none', () async {
      await CurrentDepartmentFunc().clearCurrentDepartment();
      expectNone(ItemDepartment.picked(['deleted']));
    });

    test('none when departments are off', () {
      useShop(auditShop(manageDepartments: false));
      expectNone(ItemDepartment.picked([kitchen.uuid]));
    });
  });

  group('existing (editing)', () {
    test('keeps its own department, not the selected one', () {
      expectIs(ItemDepartment.existing(kitchen.uuid), kitchen);
    });

    test('a deleted department becomes none, not the selected one', () {
      expectNone(ItemDepartment.existing('deleted'));
      expectNone(ItemDepartment.existing(null));
    });

    test('a department this staff can\'t see is not a deleted one', () async {
      await loginAs(AuditRole.waiter, department: bar);
      expect(DepartmentProvider().departments, [bar]);
      expectIs(ItemDepartment.existing(kitchen.uuid), kitchen);
    });
  });

  // Copies go to the department picked in the dialog, whatever is
  // selected.
  group('Copy To Department(s)', () {
    setUp(() {
      returnDepartmentProvider().multipleSelectedDepartments = [kitchen];
    });

    for (final selected in [bar, null]) {
      final state = selected == null ? 'none selected' : 'Bar selected';

      test('product, $state', () async {
        await loginAs(AuditRole.owner, department: selected);
        await CreatedProductFunc().clearProducts();
        final source = product('copy-src-$state', department: laundry);
        await ProductsFunc().createProduct(source);
        returnData().selectedProducts = [source];
        expect(await returnData().duplicateSelectedProductsForDepartments(), 1);

        final json = CreatedProductFunc()
            .getProducts()
            .single
            .product
            .toJson(isIncludeQuantity: true);
        expect(json['department_uuid'], kitchen.uuid);
        expect(json['department_name'], kitchen.name);
        expect(json['department_uuids'], [kitchen.uuid]);
        final saved = ProductsFunc().getSingleProduct(uuid: json['uuid'])!;
        expect(saved.departmentUuid, kitchen.uuid);
        expect(saved.departmentUuids, [kitchen.uuid]);
      });

      test('production item, $state', () async {
        await loginAs(AuditRole.owner, department: selected);
        final provider = returnProductionItemsProvider();
        provider.selectedProductionItems = [
          ProductionItem(
            uuid: 'pi-src-$state',
            name: 'Cake',
            unit: 'Each',
            costPrice: 10,
            quantity: 1,
            shopId: auditShopId,
            departmentName: laundry.name,
            departmentUuid: laundry.uuid,
            isManaged: true,
            groupUnit: null,
            qttyPerGroup: null,
            categories: [],
            useGroupUnit: false,
            unitsList: [],
          ),
        ];
        final before = {
          for (final i in provider.productionItemListMain) i.uuid,
        };
        expect(
          await provider.duplicateSelectedProductionItemsForDepartments(),
          1,
        );
        final copy = provider.productionItemListMain.singleWhere(
          (i) => !before.contains(i.uuid),
        );
        expect(copy.departmentUuid, kitchen.uuid);
        expect(copy.departmentName, kitchen.name);
        final json = copy.toJson(isIncludeQuantity: true);
        expect(json['department_uuid'], kitchen.uuid);
        expect(json['department_name'], kitchen.name);
      });

      test('material, $state', () async {
        await loginAs(AuditRole.owner, department: selected);
        final provider = returnMaterialsProvider();
        provider.selectedMaterials = [
          MaterialClass(
            uuid: 'mat-src-$state',
            name: 'Flour',
            unit: 'Each',
            costPrice: 10,
            quantity: 1,
            shopId: auditShopId,
            departmentName: laundry.name,
            departmentUuid: laundry.uuid,
            isManaged: true,
            groupUnit: null,
            qttyPerGroup: null,
            categories: [],
            useGroupUnit: false,
            unitsList: [],
          ),
        ];
        final before = {for (final m in provider.materialListMain) m.uuid};
        expect(await provider.duplicateSelectedMaterialsForDepartments(), 1);
        final copy = provider.materialListMain.singleWhere(
          (m) => !before.contains(m.uuid),
        );
        expect(copy.departmentUuid, kitchen.uuid);
        expect(copy.departmentName, kitchen.name);
        final json = copy.toJson(isIncludeQuantity: true);
        expect(json['department_uuid'], kitchen.uuid);
        expect(json['department_name'], kitchen.name);
      });
    }
  });

  group('transfer that creates the item', () {
    test('to another branch: no department', () async {
      await waitForSync();
      requests.clear();
      final source = product('branch-src', department: bar);
      final created =
          await ProductLinkingHelper.createDestinationProductFromTransfer(
            sourceProduct: source,
            enteredTransferQuantity: 5,
            unitUuid: null,
            isBranchTransfer: true,
            targetShop: auditShop().copyWith(shopId: 2),
          );
      expect(created, isNotNull);
      expect(created!.departmentUuid, isNull);
      expect(created.departmentName, isNull);
      expect(created.departmentUuids, isEmpty);

      Map<String, dynamic> sent(String table) =>
          jsonDecode(
                requests
                    .singleWhere(
                      (r) =>
                          r.method == 'POST' && r.url.path.endsWith('/$table'),
                    )
                    .body,
              )
              as Map<String, dynamic>;
      final json = sent('products');
      expect(json['shop_id'], 2);
      expect(json.containsKey('department_uuid'), isTrue);
      expect(json['department_uuid'], isNull);
      expect(json['department_name'], isNull);
      expect(json['department_uuids'], isEmpty);
      expect(sent('item_history')['department_uuid'], isNull);
      // The source keeps its own.
      expect(source.departmentUuid, bar.uuid);
      expect(source.departmentUuids, [bar.uuid]);
    });

    // The category and storage of this shop don't exist in the other.
    TempProductClass stocked(String uuid) =>
        product(uuid, department: bar)
          ..category = 'Drinks'
          ..categoryUuid = 'cat-old'
          ..categories = ['cat-old', 'cat-new']
          ..storageUuid = 'storage-1';

    void expectStocked(TempProductClass item) {
      expect(item.category, 'Drinks');
      expect(item.categoryUuid, 'cat-old');
      expect(item.categories, ['cat-old', 'cat-new']);
      expect(item.storageUuid, 'storage-1');
    }

    test('to another branch: no category or storage link', () async {
      await waitForSync();
      requests.clear();
      final source = stocked('branch-stocked');
      final created =
          await ProductLinkingHelper.createDestinationProductFromTransfer(
            sourceProduct: source,
            enteredTransferQuantity: 5,
            unitUuid: null,
            isBranchTransfer: true,
            targetShop: auditShop().copyWith(shopId: 2),
          );
      expect(created!.category, isNull);
      expect(created.categoryUuid, isNull);
      expect(created.categories, isEmpty);
      expect(created.storageUuid, isNull);
      final json =
          jsonDecode(
                requests
                    .singleWhere(
                      (r) =>
                          r.method == 'POST' && r.url.path.endsWith('/products'),
                    )
                    .body,
              )
              as Map<String, dynamic>;
      for (final column in ['category_uuid', 'storage_uuid']) {
        expect(json.containsKey(column), isTrue, reason: column);
        expect(json[column], isNull, reason: column);
      }
      expect(json['categories'], isEmpty);
      expectStocked(source);
    });

    test('to another department: keeps them, as before', () async {
      final source = stocked('dept-stocked');
      final created =
          await ProductLinkingHelper.createDestinationProductFromTransfer(
            sourceProduct: source,
            enteredTransferQuantity: 5,
            unitUuid: null,
            isBranchTransfer: false,
            targetDepartment: kitchen,
          );
      expectStocked(created!);
      expectStocked(source);
    });

    test('to another department: that department', () async {
      await CreatedProductFunc().clearProducts();
      final created =
          await ProductLinkingHelper.createDestinationProductFromTransfer(
            sourceProduct: product('dept-src', department: bar),
            enteredTransferQuantity: 5,
            unitUuid: null,
            isBranchTransfer: false,
            targetDepartment: kitchen,
          );
      expect(created!.departmentUuid, kitchen.uuid);
      final json = CreatedProductFunc()
          .getProducts()
          .singleWhere((p) => p.product.uuid == created.uuid)
          .product
          .toJson(isIncludeQuantity: true);
      expect(json['department_uuid'], kitchen.uuid);
      expect(json['department_name'], kitchen.name);
      expect(json['department_uuids'], [kitchen.uuid]);
    });
  });

  // An open form keeps its fields in DataProvider. The product sync
  // used to clear them when it finished.
  group('the product sync leaves an open form alone', () {
    void fillForm() {
      final data = returnData();
      data.clearFields();
      data.initDepartments(departments: [bar.uuid]);
      data.setDepartment(bar.uuid);
      data.initCategories(categories: ['cat-1']);
      data.selectUnit('Bag');
      data.initUnitsList(productUuid: 'form', unitsListNew: []);
      data.isManaged = false;
      data.setCustomPrice = true;
      data.useMultiplePrices = true;
      data.expiryDate = DateTime.utc(2027);
    }

    void expectFormKept() {
      final data = returnData();
      expect(data.selectedDepartments, [bar.uuid]);
      expect(data.departmentUuid, bar.uuid);
      expect(data.selectedCategories, ['cat-1']);
      expect(data.selectedUnit, 'Bag');
      expect(data.isManaged, isFalse);
      expect(data.setCustomPrice, isTrue);
      expect(data.useMultiplePrices, isTrue);
      expect(data.expiryDate, DateTime.utc(2027));
    }

    setUp(() async {
      await waitForSync();
      await CreatedProductFunc().clearProducts();
      await UpdatedProductsFunc().clearupdatedProducts();
      await DeletedProductsFunc().clearDeletedProducts();
    });
    tearDown(() => returnData().clearFields());

    test('after uploading created products', () async {
      await returnData().createProduct(
        isMultiple: true,
        product: product('sync-new', department: bar),
        itemHistory: _history(),
      );
      await waitForSync();
      expect(CreatedProductFunc().getProducts(), isNotEmpty);
      fillForm();
      goOnline();
      await returnData().createProductsSync();
      expect(CreatedProductFunc().getProducts(), isEmpty);
      expectFormKept();
    });

    test('after uploading changed products', () async {
      await UpdatedProductsFunc().createUpdatedProduct(
        UpdatedProducts(
          product: product('sync-changed', department: bar),
          includeQuantity: false,
        ),
      );
      fillForm();
      goOnline();
      await returnData().updateProductsSync();
      expect(UpdatedProductsFunc().getProducts(), isEmpty);
      expectFormKept();
    });

    test('after uploading deleted products', () async {
      await DeletedProductsFunc().createDeletedProduct(
        DeletedProducts(productUuid: 'sync-gone', date: DateTime.now()),
      );
      fillForm();
      goOnline();
      await returnData().deleteProductsSync();
      expect(DeletedProductsFunc().getProductIds(), isEmpty);
      expectFormKept();
    });
  });
}

ItemHistory _history() => ItemHistory(
  source: ItemHistoryEventClass.manualSource,
  destination: ItemHistoryEventClass.productDestination,
  event: ItemHistoryEventClass.itemCreated,
  isManaged: true,
  unit: 'Each',
  primaryUnit: 'Each',
  shopId: auditShopId,
  title: 'Item Created',
  quantityChange: 0,
  newValue: '0',
  desc: 'Item Created Now',
  isIncreased: true,
  oldValue: '0',
);
