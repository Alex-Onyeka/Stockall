import 'dart:convert';
import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class ServicesFunc {
  static final ServicesFunc instance = ServicesFunc._internal();
  factory ServicesFunc() => instance;
  ServicesFunc._internal();

  late Box<ServiceModel> servicesBox;
  final String servicesBoxName = 'ServicesBoxStockall';

  late Box<String> pendingSyncBox;
  final String pendingSyncBoxName = 'ServicesPendingSyncBoxStockall';

  bool _initialized = false;

  Future<void> init() async {
    if (!Hive.isAdapterRegistered(ServiceModelAdapter().typeId)) {
      Hive.registerAdapter(ServiceModelAdapter());
    }
    servicesBox = await openBoxSafely<ServiceModel>(servicesBoxName);
    pendingSyncBox = await openBoxSafely<String>(pendingSyncBoxName);
    _initialized = true;
    await mainLocalLog('Services Box Initialized');
  }

  // -------------------------------------------------------------
  // SERVICE CATALOGUE LOCAL OPERATIONS
  // -------------------------------------------------------------

  List<ServiceModel> getServices(int shopId) {
    if (!_initialized) return [];
    try {
      final list = servicesBox.values
          .where((service) => service.shopId == shopId)
          .toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    } catch (e) {
      return [];
    }
  }

  List<ServiceModel> getServicesByStatus(int shopId, ServiceStatus status) {
    return getServices(shopId)
        .where((s) => s.serviceStatusEnum == status)
        .toList();
  }

  ServiceModel? getService(String uuid) {
    if (!_initialized) return null;
    try {
      return servicesBox.get(uuid);
    } catch (e) {
      return null;
    }
  }

  Future<int> insertAllServices(int shopId, List<ServiceModel> services) async {
    if (!_initialized) return 0;
    try {
      final keysToRemove = servicesBox.values
          .where((s) => s.shopId == shopId)
          .map((s) => s.uuid)
          .toList();
      await servicesBox.deleteAll(keysToRemove);

      final map = {for (var s in services) s.uuid: s};
      await servicesBox.putAll(map);
      await mainLocalLog('Offline Services inserted count: ${services.length}');
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Services insert error: $e');
      return 0;
    }
  }

  Future<int> putService(ServiceModel service) async {
    if (!_initialized) return 0;
    try {
      await servicesBox.put(service.uuid, service);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Put Service error: $e');
      return 0;
    }
  }

  Future<int> updateServiceStatus(String uuid, ServiceStatus status) async {
    final service = getService(uuid);
    if (service == null) return 0;
    service.serviceStatusEnum = status;
    service.updatedAt = DateTime.now();
    return await putService(service);
  }

  Future<int> updateServicePricing(
    String uuid,
    ServicePricingConfig config,
  ) async {
    final service = getService(uuid);
    if (service == null) return 0;
    service.applyPricingConfig(config);
    service.updatedAt = DateTime.now();
    return await putService(service);
  }

  Future<int> deleteService(String uuid) async {
    if (!_initialized) return 0;
    try {
      await servicesBox.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Delete Service error: $e');
      return 0;
    }
  }

  // -------------------------------------------------------------
  // OFFLINE SYNC QUEUE
  // -------------------------------------------------------------

  Future<void> queueSyncOperation({
    required String entity, // 'service' | 'service_record'
    required String action, // 'create' | 'update' | 'delete'
    required String uuid,
    required int shopId,
    Map<String, dynamic>? payload,
  }) async {
    if (!_initialized) return;
    final key = '${entity}_$uuid';
    final entry = jsonEncode({
      'entity': entity,
      'action': action,
      'uuid': uuid,
      'shop_id': shopId,
      'payload': payload,
      'queued_at': DateTime.now().toIso8601String(),
    });
    await pendingSyncBox.put(key, entry);
  }

  List<Map<String, dynamic>> getPendingSyncOperations() {
    if (!_initialized) return [];
    final ops = <Map<String, dynamic>>[];
    for (final key in pendingSyncBox.keys) {
      final raw = pendingSyncBox.get(key);
      if (raw == null) continue;
      try {
        final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        decoded['_key'] = key.toString();
        ops.add(decoded);
      } catch (_) {}
    }
    return ops;
  }

  Future<void> removePendingSyncOperation(String key) async {
    if (!_initialized) return;
    await pendingSyncBox.delete(key);
  }

  bool isSynced() {
    if (!_initialized) return true;
    return pendingSyncBox.isEmpty;
  }

  int pendingCount() {
    if (!_initialized) return 0;
    return pendingSyncBox.length;
  }

  Future<void> clearAll() async {
    if (!_initialized) return;
    await servicesBox.clear();
    await pendingSyncBox.clear();
  }
}
