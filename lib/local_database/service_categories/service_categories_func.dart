import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_category_class.dart';
import 'package:stockall/classes/services/unsynced/created_service_category.dart';
import 'package:stockall/classes/services/unsynced/deleted_service_category.dart';
import 'package:stockall/classes/services/unsynced/updated_service_category.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class CreatedServiceCategoriesFunc {
  static final CreatedServiceCategoriesFunc instance =
      CreatedServiceCategoriesFunc._internal();
  factory CreatedServiceCategoriesFunc() => instance;
  CreatedServiceCategoriesFunc._internal();

  Box<CreatedServiceCategory>? _box;
  final String boxName = 'createdServiceCategoriesBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(ServiceCategoryClassAdapter());
    safeRegisterAdapter(CreatedServiceCategoryAdapter());
    _box = await openBoxSafely<CreatedServiceCategory>(boxName);
  }

  List<CreatedServiceCategory> getAll() =>
      (_box == null || !_box!.isOpen) ? [] : _box!.values.toList();

  bool contains(String uuid) =>
      _box != null && _box!.isOpen && _box!.containsKey(uuid);

  CreatedServiceCategory? get(String uuid) =>
      (_box == null || !_box!.isOpen) ? null : _box!.get(uuid);

  Future<void> put(CreatedServiceCategory item) async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.put(item.category.uuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.delete(uuid);
  }

  Future<void> clear() async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.clear();
  }
}

class UpdatedServiceCategoriesFunc {
  static final UpdatedServiceCategoriesFunc instance =
      UpdatedServiceCategoriesFunc._internal();
  factory UpdatedServiceCategoriesFunc() => instance;
  UpdatedServiceCategoriesFunc._internal();

  Box<UpdatedServiceCategory>? _box;
  final String boxName = 'updatedServiceCategoriesBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(ServiceCategoryClassAdapter());
    safeRegisterAdapter(UpdatedServiceCategoryAdapter());
    _box = await openBoxSafely<UpdatedServiceCategory>(boxName);
  }

  List<UpdatedServiceCategory> getAll() =>
      (_box == null || !_box!.isOpen) ? [] : _box!.values.toList();

  UpdatedServiceCategory? get(String uuid) =>
      (_box == null || !_box!.isOpen) ? null : _box!.get(uuid);

  Future<void> put(UpdatedServiceCategory item) async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.put(item.category.uuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.delete(uuid);
  }

  Future<void> clear() async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.clear();
  }
}

class DeletedServiceCategoriesFunc {
  static final DeletedServiceCategoriesFunc instance =
      DeletedServiceCategoriesFunc._internal();
  factory DeletedServiceCategoriesFunc() => instance;
  DeletedServiceCategoriesFunc._internal();

  Box<DeletedServiceCategory>? _box;
  final String boxName = 'deletedServiceCategoriesBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(DeletedServiceCategoryAdapter());
    _box = await openBoxSafely<DeletedServiceCategory>(boxName);
  }

  List<DeletedServiceCategory> getAll() =>
      (_box == null || !_box!.isOpen) ? [] : _box!.values.toList();

  Future<void> put(DeletedServiceCategory item) async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.put(item.categoryUuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.delete(uuid);
  }

  Future<void> clear() async {
    if (_box == null || !_box!.isOpen) return;
    await _box!.clear();
  }
}

class ServiceCategoriesFunc {
  static final ServiceCategoriesFunc instance =
      ServiceCategoriesFunc._internal();
  factory ServiceCategoriesFunc() => instance;
  ServiceCategoriesFunc._internal();

  Box<ServiceCategoryClass>? _box;
  final String boxName = 'serviceCategoriesBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(ServiceCategoryClassAdapter());
    _box = await openBoxSafely<ServiceCategoryClass>(boxName);
    await CreatedServiceCategoriesFunc().init();
    await UpdatedServiceCategoriesFunc().init();
    await DeletedServiceCategoriesFunc().init();
    await mainLocalLog('Service Categories Box Initialized');
  }

  List<ServiceCategoryClass> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    final items = _box!.values.toList();
    items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return items;
  }

  ServiceCategoryClass? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return _box!.get(uuid);
  }

  Future<int> insertAll(List<ServiceCategoryClass> items) async {
    if (_box == null || !_box!.isOpen) return 0;
    await _box!.clear();
    await _box!.putAll({for (final item in items) item.uuid: item});
    return 1;
  }

  Future<int> put(ServiceCategoryClass item) async {
    if (_box == null || !_box!.isOpen) return 0;
    await _box!.put(item.uuid, item);
    return 1;
  }

  Future<int> delete(String uuid) async {
    if (_box == null || !_box!.isOpen) return 0;
    await _box!.delete(uuid);
    return 1;
  }

  Future<int> clear() async {
    if (_box == null || !_box!.isOpen) return 0;
    await _box!.clear();
    return 1;
  }

  bool hasPendingChanges() {
    return CreatedServiceCategoriesFunc().getAll().isNotEmpty ||
        UpdatedServiceCategoriesFunc().getAll().isNotEmpty ||
        DeletedServiceCategoriesFunc().getAll().isNotEmpty;
  }
}
