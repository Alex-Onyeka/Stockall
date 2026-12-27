import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_storage_records/storage_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class StorageRecordsFunc {
  static final StorageRecordsFunc _instance = StorageRecordsFunc._internal();
  factory StorageRecordsFunc() => _instance;
  StorageRecordsFunc._internal();

  final String boxName = 'storageRecordsBox';
  Box<StorageRecord>? _box;

  Future<void> init() async {
    _box = await openBoxSafely<StorageRecord>(boxName);
    await mainLocalLog('Storage Records Box Initialized');
  }

  Box<StorageRecord> get box => _box!;

  List<StorageRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    final list = _box!.values.toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> put(StorageRecord record) async {
    await box.put(record.uuid, record);
  }

  Future<void> insertAll(List<StorageRecord> records) async {
    await box.clear();
    await box.putAll({for (final r in records) r.uuid: r});
  }

  Future<void> delete(String uuid) async {
    await box.delete(uuid);
  }

  Future<void> clear() async {
    if (_box != null && _box!.isOpen) {
      await _box!.clear();
    }
  }

  bool hasPendingChanges() {
    return CreatedStorageRecordsFunc().getAll().isNotEmpty ||
        UpdatedStorageRecordsFunc().getAll().isNotEmpty ||
        DeletedStorageRecordsFunc().getAll().isNotEmpty;
  }

  bool isSynced() => !hasPendingChanges();
}

class CreatedStorageRecordsFunc {
  static final CreatedStorageRecordsFunc _instance =
      CreatedStorageRecordsFunc._internal();
  factory CreatedStorageRecordsFunc() => _instance;
  CreatedStorageRecordsFunc._internal();

  final String boxName = 'createdStorageRecordsBox';
  Box<CreatedStorageRecord>? _box;

  Future<void> init() async {
    _box = await openBoxSafely<CreatedStorageRecord>(boxName);
  }

  List<CreatedStorageRecord> getAll() =>
      (_box != null && _box!.isOpen) ? _box!.values.toList() : [];

  bool contains(String uuid) =>
      _box != null && _box!.isOpen && _box!.containsKey(uuid);

  Future<void> put(CreatedStorageRecord item) async {
    await _box!.put(item.record.uuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box != null && _box!.isOpen) await _box!.delete(uuid);
  }

  Future<void> clear() async {
    if (_box != null && _box!.isOpen) await _box!.clear();
  }
}

class UpdatedStorageRecordsFunc {
  static final UpdatedStorageRecordsFunc _instance =
      UpdatedStorageRecordsFunc._internal();
  factory UpdatedStorageRecordsFunc() => _instance;
  UpdatedStorageRecordsFunc._internal();

  final String boxName = 'updatedStorageRecordsBox';
  Box<UpdatedStorageRecord>? _box;

  Future<void> init() async {
    _box = await openBoxSafely<UpdatedStorageRecord>(boxName);
  }

  List<UpdatedStorageRecord> getAll() =>
      (_box != null && _box!.isOpen) ? _box!.values.toList() : [];

  Future<void> put(UpdatedStorageRecord item) async {
    await _box!.put(item.record.uuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box != null && _box!.isOpen) await _box!.delete(uuid);
  }

  Future<void> clear() async {
    if (_box != null && _box!.isOpen) await _box!.clear();
  }
}

class DeletedStorageRecordsFunc {
  static final DeletedStorageRecordsFunc _instance =
      DeletedStorageRecordsFunc._internal();
  factory DeletedStorageRecordsFunc() => _instance;
  DeletedStorageRecordsFunc._internal();

  final String boxName = 'deletedStorageRecordsBox';
  Box<DeletedStorageRecord>? _box;

  Future<void> init() async {
    _box = await openBoxSafely<DeletedStorageRecord>(boxName);
  }

  List<DeletedStorageRecord> getAll() =>
      (_box != null && _box!.isOpen) ? _box!.values.toList() : [];

  Future<void> put(DeletedStorageRecord item) async {
    await _box!.put(item.recordUuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box != null && _box!.isOpen) await _box!.delete(uuid);
  }

  Future<void> clear() async {
    if (_box != null && _box!.isOpen) await _box!.clear();
  }
}
