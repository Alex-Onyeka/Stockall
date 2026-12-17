import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/bulk_upload/bulk_product_validator.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_current_department/temp_current_department.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_production_folder/temp_material_class/material_class.dart';
import 'package:stockall/classes/temp_production_folder/temp_production_items/production_item.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/department_current/current_department_func.dart';
import 'package:stockall/local_database/department_func/departments_func.dart';
import 'package:stockall/local_database/materials/materials_func.dart';
import 'package:stockall/local_database/materials/unsync_funcs/created_materials/created_materials_func.dart';
import 'package:stockall/local_database/materials/unsync_funcs/updated_materials/updated_materials_func.dart';
import 'package:stockall/local_database/production_items/production_items_func.dart';
import 'package:stockall/local_database/production_items/unsync_funcs/created/created_production_items_func.dart';
import 'package:stockall/local_database/production_items/unsync_funcs/updated/updated_production_items_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/created_products/created_product_func.dart';
import 'package:stockall/local_database/room_categories/room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/created/created_room_categories_func.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/created/created_rooms_func.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/production/materials_page/add_material/add_material.dart';
import 'package:stockall/pages/production/production_items/add_production_item/add_production_item.dart';
import 'package:stockall/pages/products/add_product_one/add_product.dart';
import 'package:stockall/pages/products/bulk_upload/bulk_upload_products_page.dart';
import 'package:stockall/pages/rooms/add_room/add_room_page.dart';
import 'package:stockall/pages/rooms/room_categories/room_categories_page.dart';
import 'package:stockall/pages/services/add_service/add_service_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/production_folder/materials_provider.dart';
import 'package:stockall/providers/production_folder/production_items_provider.dart';
import 'package:stockall/providers/room_categories_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/sub_staff_provider.dart';

import 'hotel_screen_harness.dart';
import 'services/service_sale_fixtures.dart';

// Every way of adding an item, through its own page, at a mobile and a
// desktop width: with a department selected the item is added to it,
// with none selected it has no department. Checked in Hive, in the JSON
// queued for the server and in the app's own lists.
//
// Saves run on the real clock (tapReal): a log on the fake clock would
// hang every later save.

final bar = DepartmentClass(
  uuid: 'dept-bar',
  createdAt: DateTime.utc(2026),
  shopId: 1,
  name: 'Bar',
);
final kitchen = DepartmentClass(
  uuid: 'dept-kitchen',
  createdAt: DateTime.utc(2026),
  shopId: 1,
  name: 'Kitchen',
);

Future<void> select(DepartmentClass? department) async {
  await CurrentDepartmentFunc().clearCurrentDepartment();
  if (department != null) {
    await CurrentDepartmentFunc().createCurrentDepartment(
      TempCurrentDepartment(currentDepartmentId: department.uuid),
    );
  }
}

// The app's text fields show their hint as the label.
Finder field(String hint) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == hint,
);
Finder key(String k) => find.byKey(ValueKey(k));
Finder inConfirm(String text) => find.descendant(
  of: find.byType(ConfirmationAlert).last,
  matching: find.text(text),
);

Future<void> tapReal(WidgetTester tester, Finder finder, {int ms = 100}) async {
  await tester.ensureVisible(finder);
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(Duration(milliseconds: ms));
  });
  await settle(tester);
  await finishLogs(tester);
}

// Waits for the log queue to empty. A log started between two real-clock
// steps needs both file access (real clock) and a pump to finish; left
// half done, it blocks every later save.
Future<void> finishLogs(WidgetTester tester) async {
  var done = false;
  await tester.runAsync(() async {
    mainLocalLog('Test: logs done').whenComplete(() => done = true);
  });
  for (var i = 0; i < 200 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(done, isTrue, reason: 'the log queue is stuck');
}

Future<void> type(WidgetTester tester,Finder finder, String text) async {
  await tester.ensureVisible(finder);
  await tester.enterText(finder, text);
  await tester.pump();
}

// Opens [page] from another one, so it can pop.
Future<void> openPage(WidgetTester tester, Widget page, Size size) async {
  // A fresh navigator: one kept from the last page would open that again.
  await tester.pumpWidget(const SizedBox());
  await pumpSales(
    tester,
    MultiProvider(
      providers: [
        ChangeNotifierProvider<MaterialsProvider>.value(
          value: MaterialsProvider(),
        ),
        ChangeNotifierProvider<ProductionItemsProvider>.value(
          value: ProductionItemsProvider(),
        ),
        ChangeNotifierProvider<RoomsProvider>.value(value: RoomsProvider()),
        ChangeNotifierProvider<RoomCategoriesProvider>.value(
          value: RoomCategoriesProvider(),
        ),
        ChangeNotifierProvider<SubStaffProvider>.value(
          value: SubStaffProvider(),
        ),
        ChangeNotifierProvider<ConnectivityProvider>.value(
          value: ConnectivityProvider(),
        ),
      ],
      // A navigator inside these providers, so the page can read them.
      child: Navigator(
        onGenerateRoute:
            (_) => MaterialPageRoute(
              builder:
                  (context) => Scaffold(
                    body: Center(
                      child: TextButton(
                        onPressed:
                            () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => page),
                            ),
                        child: const Text('open'),
                      ),
                    ),
                  ),
            ),
      ),
    ),
    size: size,
  );
  await tapReal(tester, find.text('open'));
}

typedef Json = Map<String, dynamic>;

/// A way of adding items. [add] adds [count] items named "[name] 1",
/// "[name] 2"...
class AddPath {
  final String label;
  final int count;
  final Future<void> Function(WidgetTester tester, String name, Size size) add;

  /// The items in Hive, in the sync queue and in the app's list (which
  /// follows the selected department), as JSON.
  final List<Json> Function() stored;
  final List<Json> Function() queued;
  final List<Json> Function() listed;

  const AddPath(
    this.label, {
    this.count = 1,
    required this.add,
    required this.stored,
    required this.queued,
    required this.listed,
  });
}

List<Json> storedProducts() => [
  for (final p in ProductsFunc().getProducts())
    p.toJson(isIncludeQuantity: true),
];
List<Json> queuedProducts() => [
  for (final p in CreatedProductFunc().getProducts())
    p.product.toJson(isIncludeQuantity: true),
];
List<Json> listedProducts() => [
  for (final p in returnData().productList()) p.toJson(isIncludeQuantity: true),
];
List<Json> storedRooms() => [
  for (final r in RoomsFunc().getAll()) r.toJson(),
];
List<Json> queuedRooms() => [
  for (final r in CreatedRoomsFunc().getAll()) r.room.toJson(),
];
List<Json> listedRooms() => [
  for (final r in RoomsProvider().rooms()) r.toJson(),
];
List<Json> storedServices() => [
  for (final s in ServicesFunc().getServices(1)) s.toJson(),
];
List<Json> queuedServices() => [
  for (final op in ServicesFunc().getPendingSyncOperations())
    if (op['payload'] is Map) Map<String, dynamic>.from(op['payload'] as Map),
];
// The same rule the services page applies.
List<Json> listedServices() => [
  for (final s in ServicesProvider().services)
    if (returnDepartmentProvider().matchesCurrentDepartment(
      departmentUuids: s.departmentUuids,
      includeUnassignedWhenDeptSelected: true,
    ))
      s.toJson(),
];

final paths = [
  AddPath(
    'product: Add Item',
    add: (tester, name, size) async {
      await openPage(tester, const AddProduct(), size);
      await type(tester, field('Enter Item Name').first, '$name 1');
      await tapReal(tester, find.text('Create Item').last);
      await tapReal(tester, inConfirm('Proceed'), ms: 500);
    },
    stored: storedProducts,
    queued: queuedProducts,
    listed: listedProducts,
  ),
  AddPath(
    'product: Add Multiple',
    count: 2,
    add: (tester, name, size) async {
      await openPage(tester, const AddProduct(), size);
      await tapReal(tester, key('addMultipleProductsSwitch'));
      await type(tester, key('productDraftName-1'), '$name 1');
      await tester.scrollUntilVisible(
        key('addAnotherProduct'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tapReal(tester, key('addAnotherProduct'), ms: 400);
      await type(tester, key('productDraftName-2'), '$name 2');
      await tester.ensureVisible(key('createProducts'));
      await tapReal(tester, key('createProducts'));
      await tapReal(tester, inConfirm('Proceed'), ms: 600);
    },
    stored: storedProducts,
    queued: queuedProducts,
    listed: listedProducts,
  ),
  AddPath(
    'product: bulk upload',
    count: 2,
    add: (tester, name, size) async {
      await openPage(tester, const BulkUploadProductsPage(), size);
      BulkProductRow row(int n) => BulkProductRow(
        rowNumber: n,
        name: '$name $n',
        quantity: 5,
        costPrice: 100,
        sellingPrice: 200,
        lowQtty: 1,
        barcode: null,
        expiryDate: null,
        errors: [],
        warnings: [],
      );
      final dynamic state = tester.state(find.byType(BulkUploadProductsPage));
      await tester.runAsync(
        () =>
            state.importProducts(
                  BulkValidationResult(fileErrors: [], rows: [row(1), row(2)]),
                )
                as Future<void>,
      );
      await settle(tester);
    },
    stored: storedProducts,
    queued: queuedProducts,
    listed: listedProducts,
  ),
  AddPath(
    'room: Add Room',
    add: (tester, name, size) async {
      await openPage(tester, const AddRoomPage(), size);
      await type(tester, field('e.g. Room 101').first, '$name 1');
      await tapReal(tester, find.text('Create Room'));
      await tapReal(tester, inConfirm('Proceed'), ms: 500);
    },
    stored: storedRooms,
    queued: queuedRooms,
    listed: listedRooms,
  ),
  AddPath(
    'room: Add Multiple',
    count: 2,
    add: (tester, name, size) async {
      await openPage(tester, const AddRoomPage(), size);
      await tapReal(tester, find.text('Add Multiple'));
      await type(tester, field('e.g. Room 101').first, '$name 1');
      await tapReal(tester, find.text('Add Another Room'), ms: 400);
      await type(tester, field('e.g. Room 101').last, '$name 2');
      await tapReal(tester, find.text('Create Rooms'));
      await tapReal(tester, inConfirm('Proceed'), ms: 500);
    },
    stored: storedRooms,
    queued: queuedRooms,
    listed: listedRooms,
  ),
  AddPath(
    'room category',
    add: (tester, name, size) async {
      await openPage(tester, const RoomCategoriesPage(), size);
      await tapReal(tester, find.text('Add').first);
      await type(tester, field('e.g. Top Floor'), '$name 1');
      await tapReal(tester, find.text('Save').last);
      await tapReal(tester, inConfirm('Proceed'), ms: 500);
    },
    stored:
        () => [for (final c in RoomCategoriesFunc().getAll()) c.toJson()],
    queued:
        () => [
          for (final c in CreatedRoomCategoriesFunc().getAll())
            c.category.toJson(),
        ],
    listed:
        () => [
          for (final c in RoomCategoriesProvider().categories()) c.toJson(),
        ],
  ),
  AddPath(
    'service: Add Service',
    add: (tester, name, size) async {
      await openPage(tester, const AddServicePage(), size);
      await type(tester, field('Enter Service Name').first, '$name 1');
      returnData().setCustomPrice = true;
      await tapReal(tester, find.text('Create Service').last);
      await tapReal(tester, inConfirm('Create'), ms: 500);
    },
    stored: storedServices,
    queued: queuedServices,
    listed: listedServices,
  ),
  AddPath(
    'service: Add Multiple',
    count: 2,
    add: (tester, name, size) async {
      await openPage(tester, const AddServicePage(), size);
      await tapReal(tester, key('addMultipleServicesSwitch'));
      await type(tester, key('serviceDraftName-1'), '$name 1');
      await type(tester, key('serviceDraftPrice-1'), '1500');
      await tapReal(tester, key('addAnotherService'), ms: 400);
      await type(tester, key('serviceDraftName-2'), '$name 2');
      await type(tester, key('serviceDraftPrice-2'), '1500');
      await tapReal(tester, key('createServices'));
      await tapReal(tester, inConfirm('Proceed'), ms: 1000);
    },
    stored: storedServices,
    queued: queuedServices,
    listed: listedServices,
  ),
  AddPath(
    'production item',
    add: (tester, name, size) async {
      await openPage(tester, const AddProductionItem(), size);
      await type(tester, field('Enter Item Name').first, '$name 1');
      await tapReal(tester, find.text('Create Item').last);
      await tapReal(tester, inConfirm('Proceed'), ms: 500);
    },
    stored:
        () => [
          for (final i in ProductionItemsFunc().getProductionItems())
            i.toJson(isIncludeQuantity: true),
        ],
    queued:
        () => [
          for (final i in CreatedProductionItemsFunc().getProductionItems())
            i.productionItem.toJson(isIncludeQuantity: true),
        ],
    listed:
        () => [
          for (final i in ProductionItemsProvider().productionItemList())
            i.toJson(isIncludeQuantity: true),
        ],
  ),
  AddPath(
    'material',
    add: (tester, name, size) async {
      await openPage(tester, const AddMaterial(), size);
      await type(tester, field('Enter Material Name').first, '$name 1');
      await tapReal(tester, find.text('Create Material').last);
      // Until the page closes itself (after 2 seconds).
      await tapReal(tester, inConfirm('Proceed'), ms: 2500);
    },
    stored:
        () => [
          for (final m in MaterialsFunc().getMaterials())
            m.toJson(isIncludeQuantity: true),
        ],
    queued:
        () => [
          for (final m in CreatedMaterialsFunc().getMaterials())
            m.material.toJson(isIncludeQuantity: true),
        ],
    listed:
        () => [
          for (final m in MaterialsProvider().materialList())
            m.toJson(isIncludeQuantity: true),
        ],
  ),
];

// Whichever of the department columns the item has.
void expectDepartment(Json json, DepartmentClass? expected) {
  final one = ['department_uuid', 'department_id'].where(json.containsKey);
  expect(
    one.isNotEmpty || json.containsKey('department_uuids'),
    isTrue,
    reason: 'sends a department column',
  );
  for (final column in one) {
    expect(json[column], expected?.uuid, reason: column);
    expect(json.containsKey('department_name'), isTrue);
    expect(json['department_name'], expected?.name);
  }
  if (json.containsKey('department_uuids')) {
    expect(json['department_uuids'], [if (expected != null) expected.uuid]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpServiceSales();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (call) async => throw PlatformException(code: 'offline'),
        );
    ConnectivityProvider().isConnected = false;
    ShopProvider().userShops.first.manageDepartments = true;
    DepartmentProvider().departments = [bar, kitchen];
    await DepartmentsFunc().createDepartment(bar);
    await DepartmentsFunc().createDepartment(kitchen);
    final a = Authorizations();
    currentUser().access.addAll([
      a.viewAllDepartments,
      a.addProduct,
      a.addServices,
      a.updateServices,
      a.createRooms,
      a.createRoomCategories,
    ]);
  });
  tearDownAll(tearDownHotelHarness);

  const sizes = {'mobile': narrow, 'desktop': desktop};

  for (final path in paths) {
    group(path.label, () {
      for (final MapEntry(key: where, value: size) in sizes.entries) {
        for (final selected in [bar, null]) {
          final state = selected == null ? 'none selected' : 'Bar selected';
          testWidgets('$state, $where', (tester) async {
            await tester.runAsync(() => select(selected));
            final name = '${path.label} $where $state';
            List<Json> mine(List<Json> all) =>
                all.where((j) => '${j['name']}'.startsWith(name)).toList();

            await path.add(tester, name, size);
            await finishLogs(tester);
            expect(tester.takeException(), isNull);

            for (final list in [path.stored(), path.queued(), path.listed()]) {
              expect(mine(list), hasLength(path.count));
              for (final json in mine(list)) {
                expectDepartment(json, selected);
              }
            }
            // Not in another department's list, unless it has none
            // (those show in every department).
            await tester.runAsync(() => select(kitchen));
            if (selected != null) {
              expect(mine(path.listed()), isEmpty);
            }
          });
        }
      }
    });
  }

  // A saved item has its own units and categories: the form's lists are
  // emptied when the next form opens (clearFields), the item's are not.
  group('clearing the form leaves the saved item alone', () {
    ProductUnitsClass unit(String name, double conversion) => ProductUnitsClass(
      uuid: 'unit-$name',
      staffUuid: 'staff-a',
      staffName: 'Ada',
      createdAt: DateTime.utc(2026),
      name: name,
      conversion: conversion,
      isPrimary: conversion == 1,
      productUuid: 'set-by-form',
    );
    final pathOf = {for (final p in paths) p.label: p};

    for (final (label, hint, what, page) in [
      (
        'product: Add Item',
        'Enter Item Name',
        'Item',
        (String? uuid) => AddProduct(
          product:
              uuid == null ? null : ProductsFunc().getSingleProduct(uuid: uuid),
        ),
      ),
      (
        'production item',
        'Enter Item Name',
        'Item',
        (String? uuid) => AddProductionItem(
          productionItem:
              uuid == null
                  ? null
                  : ProductionItemsFunc().getSingleProductionItem(uuid: uuid),
        ),
      ),
      (
        'material',
        'Enter Material Name',
        'Material',
        (String? uuid) => AddMaterial(
          material:
              uuid == null
                  ? null
                  : MaterialsFunc().getSingleMaterial(uuid: uuid),
        ),
      ),
    ]) {
      for (final MapEntry(key: where, value: size) in sizes.entries) {
        testWidgets('$label, $where', (tester) async {
          await tester.runAsync(() => select(null));
          final path = pathOf[label]!;
          final name = 'Lists $label $where';
          final data = returnData();

          void expectLists() {
            for (final list in [path.stored(), path.queued()]) {
              final json = list.singleWhere((j) => j['name'] == name);
              expect(json['categories'], ['cat-1', 'cat-2']);
              expect(
                [
                  for (final u in json['units_list'] as List)
                    (u as ProductUnitsClass).name,
                ],
                unorderedEquals(['Piece', 'Carton']),
              );
            }
          }

          // Create.
          await openPage(tester, page(null), size);
          await type(tester, field(hint).first, name);
          data.initCategories(categories: ['cat-1', 'cat-2']);
          data.initUnitsList(
            productUuid: null,
            unitsListNew: [unit('Piece', 1), unit('Carton', 12)],
          );
          data.setUseMultipleUnits(true);
          await tester.pump();
          await tapReal(tester, find.text('Create $what').last);
          await tapReal(tester, inConfirm('Proceed'), ms: 2500);
          expect(tester.takeException(), isNull);
          expectLists();
          data.clearFields();
          expect(data.selectedCategories, isEmpty);
          expect(data.tempUnitsList, isEmpty);
          expectLists();

          // Open it for editing and leave without saving.
          final uuid =
              path.stored().singleWhere((j) => j['name'] == name)['uuid']
                  as String;
          await openPage(tester, page(uuid), size);
          expect(data.selectedCategories, ['cat-1', 'cat-2']);
          data.clearFields();
          expectLists();

          // Edit and save it.
          await openPage(tester, page(uuid), size);
          expect(data.tempUnitsList, hasLength(2));
          await tapReal(tester, find.text('Update $what').last);
          await tapReal(tester, inConfirm('Proceed'), ms: 2500);
          expect(tester.takeException(), isNull);
          data.clearFields();
          final saved = path.stored().singleWhere((j) => j['uuid'] == uuid);
          expect(saved['categories'], ['cat-1', 'cat-2']);
          expect(saved['units_list'], hasLength(2));
        });
      }
    }
  });

  // Only a new service starts in the selected department.
  group('editing a service, Bar selected', () {
    for (final MapEntry(key: where, value: size) in sizes.entries) {
      for (final own in [null, kitchen]) {
        final state = own == null ? 'in no department' : 'in the Kitchen';
        testWidgets('one $state stays there, $where', (tester) async {
          final uuid = 'service-${own?.uuid}-$where';
          await tester.runAsync(() async {
            await select(bar);
            await ServicesProvider().createService(
              ServiceModel(
                uuid: uuid,
                shopId: 1,
                name: 'Edit $uuid',
                setCustomPrice: true,
                departmentUuids: [if (own != null) own.uuid],
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
              ),
            );
          });
          await finishLogs(tester);

          await openPage(
            tester,
            AddServicePage(service: ServicesFunc().getService(uuid)),
            size,
          );
          expect(returnData().selectedDepartments, [
            if (own != null) own.uuid,
          ]);

          await type(
            tester,
            field('Enter Service Name').first,
            'Renamed $uuid',
          );
          await tapReal(tester, find.text('Update Service').last);
          await tapReal(tester, inConfirm('Save'), ms: 500);
          expect(tester.takeException(), isNull);
          for (final list in [storedServices(), queuedServices()]) {
            expectDepartment(
              list.singleWhere((j) => j['name'] == 'Renamed $uuid'),
              own,
            );
          }
        });
      }
    }
  });

  // The item's department was deleted: the form opens, shows none and
  // saves none (not the selected department).
  group('editing an item whose department was deleted', () {
    final material = MaterialClass(
      uuid: 'material-orphan',
      name: 'Orphan Flour',
      unit: 'Each',
      costPrice: 10,
      quantity: 1,
      lowQtty: 1,
      shopId: 1,
      departmentName: 'Gone',
      departmentUuid: 'dept-gone',
      isManaged: true,
      groupUnit: null,
      qttyPerGroup: null,
      categories: [],
      useGroupUnit: false,
      unitsList: [],
      createdAt: DateTime.utc(2026),
    );
    final item = ProductionItem(
      uuid: 'production-orphan',
      name: 'Orphan Cake',
      unit: 'Each',
      costPrice: 10,
      quantity: 1,
      shopId: 1,
      departmentName: 'Gone',
      departmentUuid: 'dept-gone',
      isManaged: true,
      groupUnit: null,
      qttyPerGroup: null,
      categories: [],
      useGroupUnit: false,
      unitsList: [],
      createdAt: DateTime.utc(2026),
    );

    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('material, $where', (tester) async {
        await tester.runAsync(() async {
          await select(bar);
          await MaterialsFunc().createMaterial(material.copyWith());
        });
        await openPage(tester, AddMaterial(material: material), size);
        expect(tester.takeException(), isNull);
        expect(find.text('Orphan Flour'), findsOneWidget);
        expect(returnData().departmentUuid, isNull);
        // The picker, under "Expand".
        await tapReal(tester, find.text('Expand'));
        expect(tester.takeException(), isNull);
        expect(find.text('Select Department'), findsWidgets);

        await tapReal(tester, find.text('Update Material').last);
        await tapReal(tester, inConfirm('Proceed'), ms: 2500);
        expect(tester.takeException(), isNull);
        final saved =
            MaterialsFunc().getSingleMaterial(uuid: 'material-orphan')!;
        expectDepartment(saved.toJson(isIncludeQuantity: false), null);
        final queued = UpdatedMaterialsFunc().getMaterials().singleWhere(
          (m) => m.material.uuid == 'material-orphan',
        );
        expectDepartment(
          queued.material.toJson(isIncludeQuantity: false),
          null,
        );
      });

      testWidgets('production item, $where', (tester) async {
        await tester.runAsync(() async {
          await select(bar);
          await ProductionItemsFunc().createProductionItem(item.copyWith());
        });
        await openPage(tester, AddProductionItem(productionItem: item), size);
        expect(tester.takeException(), isNull);
        expect(find.text('Orphan Cake'), findsOneWidget);
        expect(returnData().departmentUuid, isNull);
        await tapReal(tester, find.text('Expand'));
        expect(tester.takeException(), isNull);
        expect(find.text('Select Department'), findsWidgets);

        await tapReal(tester, find.text('Update Item').last);
        await tapReal(tester, inConfirm('Proceed'), ms: 2500);
        expect(tester.takeException(), isNull);
        final saved =
            ProductionItemsFunc().getSingleProductionItem(
              uuid: 'production-orphan',
            )!;
        expectDepartment(saved.toJson(isIncludeQuantity: false), null);
        final queued = UpdatedProductionItemsFunc()
            .getProductionItems()
            .singleWhere((i) => i.productionItem.uuid == 'production-orphan');
        expectDepartment(
          queued.productionItem.toJson(isIncludeQuantity: false),
          null,
        );
      });
    }
  });
}
