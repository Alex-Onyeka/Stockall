import 'package:hive/hive.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/main.dart';

class ServicesFunc {
  static final ServicesFunc instance = ServicesFunc._internal();
  factory ServicesFunc() => instance;
  ServicesFunc._internal();

  late Box<ServiceModel> servicesBox;
  final String servicesBoxName = 'ServicesBoxStockall';

  late Box<ServiceRecordModel> serviceRecordsBox;
  final String serviceRecordsBoxName = 'ServiceRecordsBoxStockall';

  Future<void> init() async {
    if (!Hive.isAdapterRegistered(155)) {
      Hive.registerAdapter(ServiceModelAdapter());
    }
    if (!Hive.isAdapterRegistered(156)) {
      Hive.registerAdapter(ServiceRecordModelAdapter());
    }
    servicesBox = await Hive.openBox<ServiceModel>(servicesBoxName);
    serviceRecordsBox =
        await Hive.openBox<ServiceRecordModel>(serviceRecordsBoxName);
    await mainLocalLog('Services and Service Records Boxes Initialized');
  }

  // -------------------------------------------------------------
  // SERVICE CATALOGUE LOCAL OPERATIONS
  // -------------------------------------------------------------

  List<ServiceModel> getServices(int shopId) {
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

  ServiceModel? getService(String uuid) {
    try {
      return servicesBox.get(uuid);
    } catch (e) {
      return null;
    }
  }

  Future<int> insertAllServices(int shopId, List<ServiceModel> services) async {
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
    try {
      await servicesBox.put(service.uuid, service);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Put Service error: $e');
      return 0;
    }
  }

  Future<int> deleteService(String uuid) async {
    try {
      await servicesBox.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Delete Service error: $e');
      return 0;
    }
  }

  // -------------------------------------------------------------
  // SERVICE RECORDS LOCAL OPERATIONS
  // -------------------------------------------------------------

  List<ServiceRecordModel> getServiceRecords(int shopId) {
    try {
      final list = serviceRecordsBox.values
          .where((rec) => rec.shopId == shopId)
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      return [];
    }
  }

  ServiceRecordModel? getServiceRecord(String uuid) {
    try {
      return serviceRecordsBox.get(uuid);
    } catch (e) {
      return null;
    }
  }

  Future<int> insertAllServiceRecords(
      int shopId, List<ServiceRecordModel> records) async {
    try {
      final keysToRemove = serviceRecordsBox.values
          .where((r) => r.shopId == shopId)
          .map((r) => r.uuid)
          .toList();
      await serviceRecordsBox.deleteAll(keysToRemove);

      final map = {for (var r in records) r.uuid: r};
      await serviceRecordsBox.putAll(map);
      await mainLocalLog(
          'Offline Service Records inserted count: ${records.length}');
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Records insert error: $e');
      return 0;
    }
  }

  Future<int> putServiceRecord(ServiceRecordModel record) async {
    try {
      await serviceRecordsBox.put(record.uuid, record);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Put Service Record error: $e');
      return 0;
    }
  }

  Future<int> deleteServiceRecord(String uuid) async {
    try {
      await serviceRecordsBox.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Delete Service Record error: $e');
      return 0;
    }
  }
}

