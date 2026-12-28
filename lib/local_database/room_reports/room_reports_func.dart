import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_reports/room_report.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class RoomReportsFunc {
  static final RoomReportsFunc _instance = RoomReportsFunc._internal();
  factory RoomReportsFunc() => _instance;
  RoomReportsFunc._internal();

  final String boxName = 'roomReportsBox';
  Box<RoomReport>? _box;

  Future<void> init() async {
    _box = await openBoxSafely<RoomReport>(boxName);
    await mainLocalLog('Room Reports Box Initialized');
  }

  Box<RoomReport> get box => _box!;

  List<RoomReport> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    final list = _box!.values.toList();
    list.sort((a, b) => b.reportTime.compareTo(a.reportTime));
    return list;
  }

  Future<void> put(RoomReport report) async {
    await box.put(report.uuid, report);
  }

  Future<void> insertAll(List<RoomReport> reports) async {
    await box.clear();
    await box.putAll({for (final r in reports) r.uuid: r});
  }

  Future<void> delete(String uuid) async {
    await box.delete(uuid);
  }

  Future<void> clear() async {
    if (_box != null && _box!.isOpen) {
      await _box!.clear();
    }
  }
}

class CreatedRoomReportsFunc {
  static final CreatedRoomReportsFunc _instance =
      CreatedRoomReportsFunc._internal();
  factory CreatedRoomReportsFunc() => _instance;
  CreatedRoomReportsFunc._internal();

  final String boxName = 'createdRoomReportsBox';
  Box<CreatedRoomReport>? _box;

  Future<void> init() async {
    _box = await openBoxSafely<CreatedRoomReport>(boxName);
  }

  List<CreatedRoomReport> getAll() =>
      _box != null && _box!.isOpen ? _box!.values.toList() : [];

  bool contains(String uuid) =>
      _box != null && _box!.isOpen && _box!.containsKey(uuid);

  Future<void> put(CreatedRoomReport item) async {
    await _box!.put(item.report.uuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box != null && _box!.isOpen) {
      await _box!.delete(uuid);
    }
  }

  Future<void> clear() async {
    if (_box != null && _box!.isOpen) {
      await _box!.clear();
    }
  }
}

class UpdatedRoomReportsFunc {
  static final UpdatedRoomReportsFunc _instance =
      UpdatedRoomReportsFunc._internal();
  factory UpdatedRoomReportsFunc() => _instance;
  UpdatedRoomReportsFunc._internal();

  final String boxName = 'updatedRoomReportsBox';
  Box<UpdatedRoomReport>? _box;

  Future<void> init() async {
    _box = await openBoxSafely<UpdatedRoomReport>(boxName);
  }

  List<UpdatedRoomReport> getAll() =>
      _box != null && _box!.isOpen ? _box!.values.toList() : [];

  Future<void> put(UpdatedRoomReport item) async {
    await _box!.put(item.report.uuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box != null && _box!.isOpen) {
      await _box!.delete(uuid);
    }
  }

  Future<void> clear() async {
    if (_box != null && _box!.isOpen) {
      await _box!.clear();
    }
  }
}

class DeletedRoomReportsFunc {
  static final DeletedRoomReportsFunc _instance =
      DeletedRoomReportsFunc._internal();
  factory DeletedRoomReportsFunc() => _instance;
  DeletedRoomReportsFunc._internal();

  final String boxName = 'deletedRoomReportsBox';
  Box<DeletedRoomReport>? _box;

  Future<void> init() async {
    _box = await openBoxSafely<DeletedRoomReport>(boxName);
  }

  List<DeletedRoomReport> getAll() =>
      _box != null && _box!.isOpen ? _box!.values.toList() : [];

  Future<void> put(DeletedRoomReport item) async {
    await _box!.put(item.reportUuid, item);
  }

  Future<void> delete(String uuid) async {
    if (_box != null && _box!.isOpen) {
      await _box!.delete(uuid);
    }
  }

  Future<void> clear() async {
    if (_box != null && _box!.isOpen) {
      await _box!.clear();
    }
  }
}
