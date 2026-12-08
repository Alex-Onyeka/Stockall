import 'package:hive/hive.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/business_session/unsynced/unsynced_business_session.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class BusinessSessionFunc {
  static final BusinessSessionFunc instance =
      BusinessSessionFunc._internal();
  factory BusinessSessionFunc() => instance;
  BusinessSessionFunc._internal();

  late Box<BusinessSession> sessionBox;
  late Box<UnsyncedBusinessSession> unsyncedBox;

  final String sessionBoxName = 'businessSessionBoxStockall';
  final String unsyncedBoxName = 'unsyncedBusinessSessionBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(BusinessSessionAdapter());
    safeRegisterAdapter(UnsyncedBusinessSessionAdapter());
    sessionBox = await openBoxSafely<BusinessSession>(sessionBoxName);
    unsyncedBox = await openBoxSafely<UnsyncedBusinessSession>(
      unsyncedBoxName,
    );
    await mainLocalLog('BusinessSession Box Initialized');
  }

  List<BusinessSession> getSessions(int? shopId) {
    try {
      final all =
          sessionBox.values.where((s) {
            if (shopId == null) return true;
            return s.shopId == shopId;
          }).toList();
      all.sort((a, b) => b.openedAt.compareTo(a.openedAt));
      return all;
    } catch (e, s) {
      mainLocalLog(
        'Error reading business sessions: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  Future<void> upsertSession(BusinessSession session) async {
    try {
      await sessionBox.put(session.uuid, session);
    } catch (e, s) {
      await mainLocalLog(
        'Error upserting business session: $e',
        error: e,
        stackTrace: s,
      );
    }
  }

  Future<void> insertAllForShop(
    int shopId,
    List<BusinessSession> sessions,
  ) async {
    try {
      final keysToRemove =
          sessionBox.keys.where((k) {
            final existing = sessionBox.get(k);
            return existing?.shopId == shopId;
          }).toList();
      if (keysToRemove.isNotEmpty) {
        await sessionBox.deleteAll(keysToRemove);
      }
      for (final session in sessions) {
        await sessionBox.put(session.uuid, session);
      }
    } catch (e, s) {
      await mainLocalLog(
        'Error replacing business sessions: $e',
        error: e,
        stackTrace: s,
      );
    }
  }

  Future<void> queueUnsynced(BusinessSession session) async {
    try {
      await unsyncedBox.put(
        session.uuid,
        UnsyncedBusinessSession(session: session),
      );
    } catch (e, s) {
      await mainLocalLog(
        'Error queuing unsynced business session: $e',
        error: e,
        stackTrace: s,
      );
    }
  }

  List<UnsyncedBusinessSession> getUnsynced() {
    try {
      return unsyncedBox.values.toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> removeUnsynced(String uuid) async {
    try {
      await unsyncedBox.delete(uuid);
    } catch (_) {}
  }

  Future<void> clear() async {
    try {
      await sessionBox.clear();
      await unsyncedBox.clear();
    } catch (_) {}
  }
}
