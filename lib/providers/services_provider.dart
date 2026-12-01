import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/local_database/manage_services_func/manage_services_func.dart';
import 'package:stockall/main.dart';

class ServicesProvider extends ChangeNotifier {
  static final ServicesProvider _instance =
      ServicesProvider._internal();
  factory ServicesProvider() => _instance;
  ServicesProvider._internal();

  final SupabaseClient _supabase = Supabase.instance.client;
  final ManageServicesFunc utilityBox =
      ManageServicesFunc();
  final ServicesFunc _servicesFunc = ServicesFunc();

  // -------------------------------------------------------------
  // FEATURE TOGGLE
  // -------------------------------------------------------------
  bool getIsService() {
    return utilityBox.getManageServicesLocal()?.isOn ??
        false;
  }

  Future<void> toggleManageService({
    required bool value,
  }) async {
    await utilityBox.toggleManageServicesLocal(
      value: value,
    );
    notifyListeners();
  }

  // -------------------------------------------------------------
  // SERVICE ITEM DETAILS IN ACTIVE CART
  // -------------------------------------------------------------
  final Map<String, Map<String, dynamic>>
  _serviceItemDetails = {};
  Map<String, Map<String, dynamic>>
  get serviceItemDetails => _serviceItemDetails;

  void saveItemDetails(
    String? itemUuid,
    Map<String, dynamic> details,
  ) {
    if (itemUuid != null && itemUuid.isNotEmpty) {
      _serviceItemDetails[itemUuid] = details;
    }
  }

  Map<String, dynamic>? getItemDetails(String? itemUuid) {
    if (itemUuid == null || itemUuid.isEmpty) return null;
    return _serviceItemDetails[itemUuid];
  }

  void removeItemDetails(String? itemUuid) {
    if (itemUuid != null) {
      _serviceItemDetails.remove(itemUuid);
    }
  }

  void clearAllItemDetails() {
    _serviceItemDetails.clear();
  }

  // -------------------------------------------------------------
  // SERVICE CATALOGUE STATE
  // -------------------------------------------------------------
  List<ServiceModel> _services = [];
  List<ServiceModel> get services => _services;

  bool _isLoadingServices = false;
  bool get isLoadingServices => _isLoadingServices;

  String _serviceSearchQuery = '';
  String get serviceSearchQuery => _serviceSearchQuery;

  String? _selectedCategory;
  String? get selectedCategory => _selectedCategory;

  String? _selectedDepartmentId;
  String? get selectedDepartmentId => _selectedDepartmentId;

  bool? _selectedActiveFilter;
  bool? get selectedActiveFilter => _selectedActiveFilter;

  void setServiceSearchQuery(String query) {
    _serviceSearchQuery = query.trim().toLowerCase();
    notifyListeners();
  }

  void setServiceCategoryFilter(String? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setServiceDepartmentFilter(String? departmentId) {
    _selectedDepartmentId = departmentId;
    notifyListeners();
  }

  void setServiceActiveFilter(bool? active) {
    _selectedActiveFilter = active;
    notifyListeners();
  }

  void clearServiceFilters() {
    _serviceSearchQuery = '';
    _selectedCategory = null;
    _selectedDepartmentId = null;
    _selectedActiveFilter = null;
    notifyListeners();
  }

  List<ServiceModel> get filteredServices {
    return _services.where((service) {
      if (_serviceSearchQuery.isNotEmpty) {
        final nameMatch = service.name
            .toLowerCase()
            .contains(_serviceSearchQuery);
        final codeMatch =
            service.serviceCode != null &&
            service.serviceCode!.toLowerCase().contains(
              _serviceSearchQuery,
            );
        final catMatch =
            service.category != null &&
            service.category!.toLowerCase().contains(
              _serviceSearchQuery,
            );
        if (!nameMatch && !codeMatch && !catMatch)
          return false;
      }

      if (_selectedCategory != null &&
          _selectedCategory!.isNotEmpty &&
          _selectedCategory != 'All') {
        if (service.category != _selectedCategory)
          return false;
      }

      if (_selectedDepartmentId != null &&
          _selectedDepartmentId!.isNotEmpty &&
          _selectedDepartmentId != 'All') {
        if (service.departmentId != _selectedDepartmentId)
          return false;
      }

      if (_selectedActiveFilter != null) {
        if (service.isActive != _selectedActiveFilter)
          return false;
      }

      return true;
    }).toList();
  }

  Future<void> fetchServices({
    required int shopId,
    bool forceRemote = false,
  }) async {
    // 1. Load immediately from local Hive storage
    _services = _servicesFunc.getServices(shopId);
    notifyListeners();

    // 2. Fetch latest from Supabase if online or requested
    try {
      _isLoadingServices = true;
      notifyListeners();

      final response = await _supabase
          .from('services')
          .select()
          .eq('shop_id', shopId)
          .order('name', ascending: true);

      final List<ServiceModel> remoteServices =
          (response as List)
              .map(
                (item) => ServiceModel.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList();

      // Cache locally
      await _servicesFunc.insertAllServices(
        shopId,
        remoteServices,
      );
      _services = remoteServices;
    } catch (e) {
      await mainLocalLog(
        'Error fetching remote services: $e',
      );
    } finally {
      _isLoadingServices = false;
      notifyListeners();
    }
  }

  Future<bool> createService(ServiceModel service) async {
    try {
      // 1. Save locally first
      await _servicesFunc.putService(service);
      _services.insert(0, service);
      notifyListeners();

      // 2. Sync to Supabase
      await _supabase
          .from('services')
          .insert(service.toJson());
      return true;
    } catch (e) {
      await mainLocalLog('Error creating service: $e');
      return false;
    }
  }

  Future<bool> updateService(ServiceModel service) async {
    try {
      // 1. Update locally
      await _servicesFunc.putService(service);
      final index = _services.indexWhere(
        (s) => s.uuid == service.uuid,
      );
      if (index != -1) {
        _services[index] = service;
      }
      notifyListeners();

      // 2. Sync to Supabase
      await _supabase
          .from('services')
          .update(service.toJson())
          .eq('uuid', service.uuid)
          .eq('shop_id', service.shopId);
      return true;
    } catch (e) {
      await mainLocalLog('Error updating service: $e');
      return false;
    }
  }

  Future<bool> toggleServiceActive(
    ServiceModel service,
  ) async {
    service.isActive = !service.isActive;
    service.updatedAt = DateTime.now();
    return await updateService(service);
  }

  Future<bool> deleteService(
    String serviceUuid,
    int shopId,
  ) async {
    try {
      // 1. Remove locally
      await _servicesFunc.deleteService(serviceUuid);
      _services.removeWhere((s) => s.uuid == serviceUuid);
      notifyListeners();

      // 2. Sync to Supabase
      await _supabase
          .from('services')
          .delete()
          .eq('uuid', serviceUuid)
          .eq('shop_id', shopId);
      return true;
    } catch (e) {
      await mainLocalLog('Error deleting service: $e');
      return false;
    }
  }

  // -------------------------------------------------------------
  // SERVICE RECORDS STATE
  // -------------------------------------------------------------
  List<ServiceRecordModel> _serviceRecords = [];
  List<ServiceRecordModel> get serviceRecords =>
      _serviceRecords;

  bool _isLoadingRecords = false;
  bool get isLoadingRecords => _isLoadingRecords;

  String _recordSearchQuery = '';
  String get recordSearchQuery => _recordSearchQuery;

  int? _paymentStatusFilter;
  int? get paymentStatusFilter => _paymentStatusFilter;

  int? _serviceStatusFilter;
  int? get serviceStatusFilter => _serviceStatusFilter;

  DateTime? _filterStartDate;
  DateTime? get filterStartDate => _filterStartDate;

  DateTime? _filterEndDate;
  DateTime? get filterEndDate => _filterEndDate;

  String? _filterCustomerId;
  String? get filterCustomerId => _filterCustomerId;

  String? _filterStaffId;
  String? get filterStaffId => _filterStaffId;

  void setRecordSearchQuery(String query) {
    _recordSearchQuery = query.trim().toLowerCase();
    notifyListeners();
  }

  void setPaymentStatusFilter(int? status) {
    _paymentStatusFilter = status;
    notifyListeners();
  }

  void setServiceStatusFilter(int? status) {
    _serviceStatusFilter = status;
    notifyListeners();
  }

  void setDateRangeFilter(DateTime? start, DateTime? end) {
    _filterStartDate = start;
    _filterEndDate = end;
    notifyListeners();
  }

  void setCustomerFilter(String? customerId) {
    _filterCustomerId = customerId;
    notifyListeners();
  }

  void setStaffFilter(String? staffId) {
    _filterStaffId = staffId;
    notifyListeners();
  }

  void clearRecordFilters() {
    _recordSearchQuery = '';
    _paymentStatusFilter = null;
    _serviceStatusFilter = null;
    _filterStartDate = null;
    _filterEndDate = null;
    _filterCustomerId = null;
    _filterStaffId = null;
    notifyListeners();
  }

  List<ServiceRecordModel> get filteredServiceRecords {
    return _serviceRecords.where((rec) {
      if (_recordSearchQuery.isNotEmpty) {
        final customerMatch =
            rec.customerName != null &&
            rec.customerName!.toLowerCase().contains(
              _recordSearchQuery,
            );
        final staffMatch =
            rec.userName != null &&
            rec.userName!.toLowerCase().contains(
              _recordSearchQuery,
            );
        final commentMatch =
            rec.comment != null &&
            rec.comment!.toLowerCase().contains(
              _recordSearchQuery,
            );
        final uuidMatch = rec.uuid.toLowerCase().contains(
          _recordSearchQuery,
        );
        if (!customerMatch &&
            !staffMatch &&
            !commentMatch &&
            !uuidMatch) {
          return false;
        }
      }

      if (_paymentStatusFilter != null) {
        if (rec.paymentStatus != _paymentStatusFilter)
          return false;
      }

      if (_serviceStatusFilter != null) {
        if (rec.serviceStatus != _serviceStatusFilter)
          return false;
      }

      if (_filterCustomerId != null &&
          _filterCustomerId!.isNotEmpty) {
        if (rec.customerId != _filterCustomerId)
          return false;
      }

      if (_filterStaffId != null &&
          _filterStaffId!.isNotEmpty) {
        if (rec.userId != _filterStaffId) return false;
      }

      if (_filterStartDate != null) {
        if (rec.createdAt.isBefore(_filterStartDate!))
          return false;
      }

      if (_filterEndDate != null) {
        final endOfDay = DateTime(
          _filterEndDate!.year,
          _filterEndDate!.month,
          _filterEndDate!.day,
          23,
          59,
          59,
        );
        if (rec.createdAt.isAfter(endOfDay)) return false;
      }

      return true;
    }).toList();
  }

  Future<void> fetchServiceRecords({
    required int shopId,
    bool forceRemote = false,
  }) async {
    // 1. Load cached records locally
    _serviceRecords = _servicesFunc.getServiceRecords(
      shopId,
    );
    notifyListeners();

    // 2. Fetch remote records from Supabase
    try {
      _isLoadingRecords = true;
      notifyListeners();

      final response = await _supabase
          .from('service_records')
          .select()
          .eq('shop_id', shopId)
          .order('created_at', ascending: false);

      final List<ServiceRecordModel> remoteRecords =
          (response as List)
              .map(
                (item) => ServiceRecordModel.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList();

      await _servicesFunc.insertAllServiceRecords(
        shopId,
        remoteRecords,
      );
      _serviceRecords = remoteRecords;
    } catch (e) {
      await mainLocalLog(
        'Error fetching remote service records: $e',
      );
    } finally {
      _isLoadingRecords = false;
      notifyListeners();
    }
  }

  Future<bool> createServiceRecord(
    ServiceRecordModel record,
  ) async {
    try {
      // 1. Save locally
      await _servicesFunc.putServiceRecord(record);
      _serviceRecords.insert(0, record);
      notifyListeners();

      // 2. Sync to Supabase
      await _supabase
          .from('service_records')
          .insert(record.toJson());
      return true;
    } catch (e) {
      await mainLocalLog(
        'Error creating service record: $e',
      );
      return false;
    }
  }

  Future<bool> updateServiceRecord(
    ServiceRecordModel record,
  ) async {
    try {
      record.updatedAt = DateTime.now();
      // 1. Save locally
      await _servicesFunc.putServiceRecord(record);
      final index = _serviceRecords.indexWhere(
        (r) => r.uuid == record.uuid,
      );
      if (index != -1) {
        _serviceRecords[index] = record;
      }
      notifyListeners();

      // 2. Sync to Supabase
      await _supabase
          .from('service_records')
          .update(record.toJson())
          .eq('uuid', record.uuid)
          .eq('shop_id', record.shopId);
      return true;
    } catch (e) {
      await mainLocalLog(
        'Error updating service record: $e',
      );
      return false;
    }
  }

  Future<bool> deleteServiceRecord(
    String recordUuid,
    int shopId,
  ) async {
    try {
      await _servicesFunc.deleteServiceRecord(recordUuid);
      _serviceRecords.removeWhere(
        (r) => r.uuid == recordUuid,
      );
      notifyListeners();

      await _supabase
          .from('service_records')
          .delete()
          .eq('uuid', recordUuid)
          .eq('shop_id', shopId);
      return true;
    } catch (e) {
      await mainLocalLog(
        'Error deleting service record: $e',
      );
      return false;
    }
  }

  Future<bool> recordPartPayment({
    required String recordUuid,
    required int shopId,
    required double amount,
    required int paymentMethod,
    required String staffId,
    required String staffName,
    String? reference,
  }) async {
    try {
      final index = _serviceRecords.indexWhere(
        (r) => r.uuid == recordUuid,
      );
      if (index == -1) return false;

      final record = _serviceRecords[index];
      final currentPayments =
          List<Map<String, dynamic>>.from(
            record.paymentRecords,
          );

      currentPayments.add({
        'paymentId': const Uuid().v4(),
        'amount': amount,
        'paymentMethod': paymentMethod,
        'paymentDate': DateTime.now().toIso8601String(),
        'staffId': staffId,
        'staffName': staffName,
        'reference': reference ?? '',
      });

      record.paymentRecords = currentPayments;
      record.amountPaid += amount;
      final double newBalance =
          record.totalAmount - record.amountPaid;
      record.balance = newBalance > 0 ? newBalance : 0.0;

      if (record.balance <= 0) {
        record.paymentStatus = 2; // Fully paid
      } else {
        record.paymentStatus = 1; // Partially paid
      }

      record.updatedAt = DateTime.now();

      return await updateServiceRecord(record);
    } catch (e) {
      await mainLocalLog(
        'Error recording service part payment: $e',
      );
      return false;
    }
  }

  Future<bool> updateServiceStatus({
    required String recordUuid,
    required int shopId,
    required int newStatus,
  }) async {
    try {
      final index = _serviceRecords.indexWhere(
        (r) => r.uuid == recordUuid,
      );
      if (index == -1) return false;

      final record = _serviceRecords[index];
      record.serviceStatus = newStatus;
      record.updatedAt = DateTime.now();

      return await updateServiceRecord(record);
    } catch (e) {
      await mainLocalLog(
        'Error updating service status: $e',
      );
      return false;
    }
  }
}
