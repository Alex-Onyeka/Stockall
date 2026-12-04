import 'package:hive/hive.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

// Uuids of created receipts the server rejected with a CHECK constraint
// (23514). The receipts themselves stay in CreatedReceiptsFunc and are
// retried on every sync; this only remembers why, across restarts, so
// receipts can still be pulled and a warning shown. A plain String box:
// no adapter or typeId.
class RejectedReceiptsFunc {
  static final RejectedReceiptsFunc instance =
      RejectedReceiptsFunc._internal();
  factory RejectedReceiptsFunc() => instance;
  RejectedReceiptsFunc._internal();

  Box<String>? _box;
  final String boxName = 'rejectedReceiptsBoxStockall';

  Future<void> init() async {
    _box = await openBoxSafely<String>(boxName);
  }

  Box<String> get box {
    if (_box == null) {
      throw Exception(
        'RejectedReceiptsFunc not initialized. Call RejectedReceiptsFunc().init() first.',
      );
    }
    return _box!;
  }

  // Not opened (or closed): nothing stored, like the other queues.
  bool get _isOpen => _box != null && _box!.isOpen;

  Set<String> getAll() => _isOpen ? box.values.toSet() : {};

  bool contains(String uuid) => _isOpen && box.containsKey(uuid);

  Future<void> add(String uuid) async {
    if (!_isOpen) return;
    try {
      await box.put(uuid, uuid);
    } catch (e) {
      await mainLocalLog('Error Saving Rejected Receipt $uuid: $e');
    }
  }

  Future<void> remove(String uuid) async {
    if (!_isOpen) return;
    try {
      await box.delete(uuid);
    } catch (e) {
      await mainLocalLog('Error Removing Rejected Receipt $uuid: $e');
    }
  }
}
