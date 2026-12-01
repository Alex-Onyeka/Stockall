import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/local_database/manage_services_func/manage_services_func.dart';
import 'package:stockall/local_database/sub_staff/sub_staff_func.dart';
import 'package:stockall/local_database/users/user_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';

class ServicesProvider extends ChangeNotifier {
  static final ServicesProvider _instance =
      ServicesProvider._internal();
  factory ServicesProvider() => _instance;
  ServicesProvider._internal();

  SupabaseClient get _supabase => Supabase.instance.client;
  final ManageServicesFunc utilityBox =
      ManageServicesFunc();
  final ServicesFunc _servicesFunc = ServicesFunc();

  // -------------------------------------------------------------
  // FEATURE TOGGLE (manage_services)
  // -------------------------------------------------------------
  bool getIsService() {
    try {
      final shopManage =
          returnShopProvider().userShop()?.manageServices;
      if (shopManage != null) {
        return shopManage;
      }
    } catch (_) {}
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
  // STAFF ASSIGNMENT RESOLUTION (Real User vs Sub-Staff + Default)
  // -------------------------------------------------------------

  static String _formatUserName(TempUserClass user) {
    final last = user.lastName?.trim();
    if (last != null && last.isNotEmpty) {
      return '${user.name} $last'.trim();
    }
    return user.name.trim();
  }

  /// Resolves the staff assignment for a service or service record.
  ///
  /// - If [subStaffUuid] is provided (or [staffType] == [ServiceStaffType.subStaff]),
  ///   assigns to that Sub-Staff preserving its `sub_staff.uuid`.
  /// - Else if [userId] is provided (or [staffType] == [ServiceStaffType.realUser]),
  ///   assigns to that Real User preserving its `users.user_id`.
  /// - Else (no manual assignment), automatically assigns to the currently
  ///   authenticated/logged-in user (offline-first via [LoggedInUserFunc]).
  ServiceStaffAssignment? resolveStaffAssignment({
    ServiceStaffType? staffType,
    String? userId,
    String? subStaffUuid,
    String? staffName,
    TempUserClass? currentUserOverride,
    List<TempUserClass>? usersOverride,
    List<TempSubStaff>? subStaffOverride,
  }) {
    final bool hasSubStaff =
        subStaffUuid != null &&
        subStaffUuid.trim().isNotEmpty;
    final bool hasUserId =
        userId != null && userId.trim().isNotEmpty;

    if (staffType == ServiceStaffType.subStaff ||
        (staffType == null && hasSubStaff)) {
      if (!hasSubStaff) return null;
      String? resolvedName = staffName;
      if (resolvedName == null ||
          resolvedName.trim().isEmpty) {
        final subStaffList =
            subStaffOverride ??
            SubStaffFunc().getSubStaffs();
        for (final s in subStaffList) {
          if (s.uuid == subStaffUuid) {
            resolvedName = s.staffName;
            break;
          }
        }
      }
      return ServiceStaffAssignment.subStaff(
        subStaffUuid: subStaffUuid.trim(),
        staffName: resolvedName,
      );
    }

    if (staffType == ServiceStaffType.realUser &&
            hasUserId ||
        (staffType == null && hasUserId)) {
      String? resolvedName = staffName;
      if (resolvedName == null ||
          resolvedName.trim().isEmpty) {
        final users =
            usersOverride ?? UserFunc().getUsers();
        for (final u in users) {
          if (u.userId == userId) {
            resolvedName = _formatUserName(u);
            break;
          }
        }
      }
      return ServiceStaffAssignment.realUser(
        userId: userId.trim(),
        staffName: resolvedName,
      );
    }

    // Default Assignment Behaviour: automatically assign to current logged-in user
    final TempUserClass? loggedInUser =
        currentUserOverride ??
        LoggedInUserFunc().getLoggedInUser()?.loggedInUser;
    if (loggedInUser?.userId != null &&
        loggedInUser!.userId!.isNotEmpty) {
      return ServiceStaffAssignment.realUser(
        userId: loggedInUser.userId!,
        staffName: _formatUserName(loggedInUser),
      );
    }

    try {
      final authId = _supabase.auth.currentUser?.id;
      if (authId != null && authId.isNotEmpty) {
        return ServiceStaffAssignment.realUser(
          userId: authId,
          staffName: staffName,
        );
      }
    } catch (_) {
      // Supabase may not be initialized in isolated unit tests.
    }

    return null;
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

  ServiceStatus? _selectedCatalogStatusFilter;
  ServiceStatus? get selectedCatalogStatusFilter =>
      _selectedCatalogStatusFilter;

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

  void setServiceCatalogStatusFilter(
    ServiceStatus? status,
  ) {
    _selectedCatalogStatusFilter =
        (status != null && status.isCatalogStatus)
            ? status
            : null;
    notifyListeners();
  }

  void clearServiceFilters() {
    _serviceSearchQuery = '';
    _selectedCategory = null;
    _selectedDepartmentId = null;
    _selectedActiveFilter = null;
    _selectedCatalogStatusFilter = null;
    notifyListeners();
  }

  List<ServiceModel> get filteredServices {
    return _services.where((service) {
      if (_serviceSearchQuery.isNotEmpty) {
        final nameMatch = service.name
            .toLowerCase()
            .contains(_serviceSearchQuery);
        final descMatch =
            service.description != null &&
            service.description!.toLowerCase().contains(
              _serviceSearchQuery,
            );
        if (!nameMatch && !descMatch) {
          return false;
        }
      }

      if (_selectedCategory != null &&
          _selectedCategory!.isNotEmpty &&
          _selectedCategory != 'All') {
        if (!(service.categories?.contains(
              _selectedCategory,
            ) ??
            false)) {
          return false;
        }
      }

      if (_selectedDepartmentId != null &&
          _selectedDepartmentId!.isNotEmpty &&
          _selectedDepartmentId != 'All') {
        if (!service.effectiveDepartmentUuids.contains(
          _selectedDepartmentId,
        )) {
          return false;
        }
      }

      if (_selectedActiveFilter != null) {
        if (service.isActive != _selectedActiveFilter)
          return false;
      }

      if (_selectedCatalogStatusFilter != null) {
        if (service.serviceStatusEnum !=
            _selectedCatalogStatusFilter) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  Future<void> fetchServices({
    required int shopId,
    bool forceRemote = false,
  }) async {
    _services = _servicesFunc.getServices(shopId);
    notifyListeners();

    try {
      _isLoadingServices = true;
      notifyListeners();

      final isOnline =
          await ConnectivityProvider().isOnline();
      if (!isOnline) return;

      await syncPendingOperations();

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
      if (service.createdByUserId == null ||
          service.createdByUserId!.isEmpty) {
        service.createdByUserId =
            LoggedInUserFunc().getLoggedInUser()?.loggedInUser?.userId;
      }
      if (!service.pricingConfig.isValid) {
        await mainLocalLog(
          'Invalid pricing configuration for service ${service.name}',
        );
        return false;
      }

      await _servicesFunc.putService(service);
      _services.insert(0, service);
      notifyListeners();

      final isOnline =
          await ConnectivityProvider().isOnline();
      if (isOnline) {
        try {
          await _supabase
              .from('services')
              .insert(service.toJson());
        } catch (e) {
          await _servicesFunc.queueSyncOperation(
            entity: 'service',
            action: 'create',
            uuid: service.uuid,
            shopId: service.shopId,
            payload: service.toJson(),
          );
          await mainLocalLog(
            'Queued offline service create: $e',
          );
        }
      } else {
        await _servicesFunc.queueSyncOperation(
          entity: 'service',
          action: 'create',
          uuid: service.uuid,
          shopId: service.shopId,
          payload: service.toJson(),
        );
      }
      return true;
    } catch (e) {
      await mainLocalLog('Error creating service: $e');
      return false;
    }
  }

  Future<bool> updateService(ServiceModel service) async {
    try {
      if (!service.pricingConfig.isValid) {
        await mainLocalLog(
          'Invalid pricing configuration for service ${service.name}',
        );
        return false;
      }

      service.updatedAt = DateTime.now();
      await _servicesFunc.putService(service);
      final index = _services.indexWhere(
        (s) => s.uuid == service.uuid,
      );
      if (index != -1) {
        _services[index] = service;
      }
      notifyListeners();

      final isOnline =
          await ConnectivityProvider().isOnline();
      if (isOnline) {
        try {
          await _supabase
              .from('services')
              .update(service.toJson())
              .eq('uuid', service.uuid)
              .eq('shop_id', service.shopId);
        } catch (e) {
          await _servicesFunc.queueSyncOperation(
            entity: 'service',
            action: 'update',
            uuid: service.uuid,
            shopId: service.shopId,
            payload: service.toJson(),
          );
          await mainLocalLog(
            'Queued offline service update: $e',
          );
        }
      } else {
        await _servicesFunc.queueSyncOperation(
          entity: 'service',
          action: 'update',
          uuid: service.uuid,
          shopId: service.shopId,
          payload: service.toJson(),
        );
      }
      return true;
    } catch (e) {
      await mainLocalLog('Error updating service: $e');
      return false;
    }
  }

  // -------------------------------------------------------------
  // LOCAL STATUS CATALOG & PER-SERVICE STATUS CONFIGURATION
  // -------------------------------------------------------------
  List<ServiceStatusDefinition> get defaultStatuses =>
      ServiceStatusCatalog.defaults;

  List<ServiceStatusDefinition>
  get defaultCatalogStatuses =>
      ServiceStatusCatalog.catalogDefaults;

  List<ServiceStatusDefinition>
  get defaultTransactionStatuses =>
      ServiceStatusCatalog.transactionDefaults;

  Future<bool> updateServiceAllowedStatuses({
    required String serviceUuid,
    required int shopId,
    required List<ServiceStatusDefinition> statuses,
  }) async {
    final index = _services.indexWhere(
      (s) => s.uuid == serviceUuid,
    );
    final service =
        index != -1
            ? _services[index]
            : _servicesFunc.getService(serviceUuid);
    if (service == null) return false;

    service.allowedStatuses = statuses;
    service.updatedAt = DateTime.now();
    return await updateService(service);
  }

  Future<bool> updateServiceCatalogStatus({
    required String serviceUuid,
    required int shopId,
    required ServiceStatus status,
  }) async {
    if (!status.isCatalogStatus) return false;
    final index = _services.indexWhere(
      (s) => s.uuid == serviceUuid,
    );
    final service =
        index != -1
            ? _services[index]
            : _servicesFunc.getService(serviceUuid);
    if (service == null) return false;

    service.serviceStatusEnum = status;
    service.updatedAt = DateTime.now();
    return await updateService(service);
  }

  Future<bool> updateServicePricing({
    required String serviceUuid,
    required int shopId,
    required ServicePricingConfig pricingConfig,
  }) async {
    if (!pricingConfig.isValid) return false;
    final index = _services.indexWhere(
      (s) => s.uuid == serviceUuid,
    );
    final service =
        index != -1
            ? _services[index]
            : _servicesFunc.getService(serviceUuid);
    if (service == null) return false;

    service.applyPricingConfig(pricingConfig);
    service.updatedAt = DateTime.now();
    return await updateService(service);
  }

  Future<bool> toggleServiceActive(
    ServiceModel service,
  ) async {
    final nextStatus =
        service.serviceStatusEnum == ServiceStatus.available
            ? ServiceStatus.unavailable
            : ServiceStatus.available;
    service.serviceStatusEnum = nextStatus;
    service.updatedAt = DateTime.now();
    return await updateService(service);
  }

  Future<bool> deleteService(
    String serviceUuid,
    int shopId,
  ) async {
    try {
      await _servicesFunc.deleteService(serviceUuid);
      _services.removeWhere((s) => s.uuid == serviceUuid);
      notifyListeners();

      final isOnline =
          await ConnectivityProvider().isOnline();
      if (isOnline) {
        try {
          await _supabase
              .from('services')
              .delete()
              .eq('uuid', serviceUuid)
              .eq('shop_id', shopId);
        } catch (e) {
          await _servicesFunc.queueSyncOperation(
            entity: 'service',
            action: 'delete',
            uuid: serviceUuid,
            shopId: shopId,
          );
          await mainLocalLog(
            'Queued offline service delete: $e',
          );
        }
      } else {
        await _servicesFunc.queueSyncOperation(
          entity: 'service',
          action: 'delete',
          uuid: serviceUuid,
          shopId: shopId,
        );
      }
      return true;
    } catch (e) {
      await mainLocalLog('Error deleting service: $e');
      return false;
    }
  }

  // -------------------------------------------------------------
  // SERVICE RECORDS STATE (TRANSACTIONS / BOOKINGS)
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

  ServiceStatus? _transactionStatusFilter;
  ServiceStatus? get transactionStatusFilter =>
      _transactionStatusFilter;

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

  void setTransactionStatusFilter(ServiceStatus? status) {
    _transactionStatusFilter =
        (status != null && status.isTransactionStatus)
            ? status
            : null;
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
    _transactionStatusFilter = null;
    _filterStartDate = null;
    _filterEndDate = null;
    _filterCustomerId = null;
    _filterStaffId = null;
    notifyListeners();
  }

  List<ServiceRecordModel> get filteredServiceRecords {
    return _serviceRecords.where((rec) {
      if (_recordSearchQuery.isNotEmpty) {
        final custMatch =
            rec.customerName != null &&
            rec.customerName!.toLowerCase().contains(
              _recordSearchQuery,
            );
        final uuidMatch = rec.uuid.toLowerCase().contains(
          _recordSearchQuery,
        );
        final commentMatch =
            rec.comment != null &&
            rec.comment!.toLowerCase().contains(
              _recordSearchQuery,
            );
        final itemMatch = rec.items.any(
          (item) => (item['serviceName']
                      ?.toString()
                      .toLowerCase() ??
                  '')
              .contains(_recordSearchQuery),
        );
        if (!custMatch &&
            !uuidMatch &&
            !commentMatch &&
            !itemMatch) {
          return false;
        }
      }

      if (_paymentStatusFilter != null &&
          rec.paymentStatus != _paymentStatusFilter) {
        return false;
      }

      if (_serviceStatusFilter != null &&
          rec.serviceStatus != _serviceStatusFilter) {
        return false;
      }

      if (_transactionStatusFilter != null &&
          rec.transactionStatusEnum !=
              _transactionStatusFilter) {
        return false;
      }

      if (_filterCustomerId != null &&
          _filterCustomerId!.isNotEmpty &&
          rec.customerId != _filterCustomerId) {
        return false;
      }

      if (_filterStaffId != null &&
          _filterStaffId!.isNotEmpty &&
          rec.userId != _filterStaffId &&
          rec.assignedUserId != _filterStaffId &&
          rec.assignedSubStaffUuid != _filterStaffId) {
        return false;
      }

      if (_filterStartDate != null &&
          rec.createdAt.isBefore(_filterStartDate!)) {
        return false;
      }

      if (_filterEndDate != null &&
          rec.createdAt.isAfter(_filterEndDate!)) {
        return false;
      }

      return true;
    }).toList();
  }

  Future<void> fetchServiceRecords({
    required int shopId,
    bool forceRemote = false,
  }) async {
    _serviceRecords = _servicesFunc.getServiceRecords(
      shopId,
    );
    notifyListeners();

    try {
      _isLoadingRecords = true;
      notifyListeners();

      final isOnline =
          await ConnectivityProvider().isOnline();
      if (!isOnline) return;

      await syncPendingOperations();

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
      if (record.scheduledStart != null &&
          record.scheduledEnd != null &&
          record.scheduledEnd!.isBefore(
            record.scheduledStart!,
          )) {
        await mainLocalLog(
          'Invalid schedule range on service record',
        );
        return false;
      }

      if (record.staffAssignment == null) {
        final fallbackAssignment = resolveStaffAssignment();
        if (fallbackAssignment != null) {
          record.applyStaffAssignment(fallbackAssignment);
        }
      }

      await _servicesFunc.putServiceRecord(record);
      _serviceRecords.insert(0, record);
      notifyListeners();

      final isOnline =
          await ConnectivityProvider().isOnline();
      if (isOnline) {
        try {
          await _supabase
              .from('service_records')
              .insert(record.toJson());
        } catch (e) {
          await _servicesFunc.queueSyncOperation(
            entity: 'service_record',
            action: 'create',
            uuid: record.uuid,
            shopId: record.shopId,
            payload: record.toJson(),
          );
          await mainLocalLog(
            'Queued offline service record create: $e',
          );
        }
      } else {
        await _servicesFunc.queueSyncOperation(
          entity: 'service_record',
          action: 'create',
          uuid: record.uuid,
          shopId: record.shopId,
          payload: record.toJson(),
        );
      }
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
      if (record.scheduledStart != null &&
          record.scheduledEnd != null &&
          record.scheduledEnd!.isBefore(
            record.scheduledStart!,
          )) {
        await mainLocalLog(
          'Invalid schedule range on service record',
        );
        return false;
      }

      record.updatedAt = DateTime.now();
      await _servicesFunc.putServiceRecord(record);
      final index = _serviceRecords.indexWhere(
        (r) => r.uuid == record.uuid,
      );
      if (index != -1) {
        _serviceRecords[index] = record;
      }
      notifyListeners();

      final isOnline =
          await ConnectivityProvider().isOnline();
      if (isOnline) {
        try {
          await _supabase
              .from('service_records')
              .update(record.toJson())
              .eq('uuid', record.uuid)
              .eq('shop_id', record.shopId);
        } catch (e) {
          await _servicesFunc.queueSyncOperation(
            entity: 'service_record',
            action: 'update',
            uuid: record.uuid,
            shopId: record.shopId,
            payload: record.toJson(),
          );
          await mainLocalLog(
            'Queued offline service record update: $e',
          );
        }
      } else {
        await _servicesFunc.queueSyncOperation(
          entity: 'service_record',
          action: 'update',
          uuid: record.uuid,
          shopId: record.shopId,
          payload: record.toJson(),
        );
      }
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

      final isOnline =
          await ConnectivityProvider().isOnline();
      if (isOnline) {
        try {
          await _supabase
              .from('service_records')
              .delete()
              .eq('uuid', recordUuid)
              .eq('shop_id', shopId);
        } catch (e) {
          await _servicesFunc.queueSyncOperation(
            entity: 'service_record',
            action: 'delete',
            uuid: recordUuid,
            shopId: shopId,
          );
          await mainLocalLog(
            'Queued offline service record delete: $e',
          );
        }
      } else {
        await _servicesFunc.queueSyncOperation(
          entity: 'service_record',
          action: 'delete',
          uuid: recordUuid,
          shopId: shopId,
        );
      }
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
    return await updateTransactionStatus(
      recordUuid: recordUuid,
      shopId: shopId,
      status: ServiceStatus.fromLegacyServiceStatus(
        newStatus,
      ),
    );
  }

  Future<bool> updateTransactionStatus({
    required String recordUuid,
    required int shopId,
    required ServiceStatus status,
  }) async {
    if (!status.isTransactionStatus) return false;
    return await updateTransactionStatusKey(
      recordUuid: recordUuid,
      shopId: shopId,
      statusKey: status.value,
    );
  }

  Future<bool> updateTransactionStatusKey({
    required String recordUuid,
    required int shopId,
    required String statusKey,
  }) async {
    try {
      final index = _serviceRecords.indexWhere(
        (r) => r.uuid == recordUuid,
      );
      final record =
          index != -1
              ? _serviceRecords[index]
              : _servicesFunc.getServiceRecord(recordUuid);
      if (record == null) return false;

      if (!record.setTransactionStatusKey(statusKey))
        return false;
      record.updatedAt = DateTime.now();

      return await updateServiceRecord(record);
    } catch (e) {
      await mainLocalLog(
        'Error updating transaction status: $e',
      );
      return false;
    }
  }

  Future<bool> updateServiceRecordSchedule({
    required String recordUuid,
    required int shopId,
    DateTime? scheduledStart,
    DateTime? scheduledEnd,
  }) async {
    if (scheduledStart != null &&
        scheduledEnd != null &&
        scheduledEnd.isBefore(scheduledStart)) {
      return false;
    }
    try {
      final index = _serviceRecords.indexWhere(
        (r) => r.uuid == recordUuid,
      );
      final record =
          index != -1
              ? _serviceRecords[index]
              : _servicesFunc.getServiceRecord(recordUuid);
      if (record == null) return false;

      record.scheduledStart = scheduledStart;
      record.scheduledEnd = scheduledEnd;
      record.updatedAt = DateTime.now();

      return await updateServiceRecord(record);
    } catch (e) {
      await mainLocalLog(
        'Error updating service record schedule: $e',
      );
      return false;
    }
  }

  /// Replays queued offline service and service_record mutations to Supabase.
  Future<void> syncPendingOperations() async {
    final ops = _servicesFunc.getPendingSyncOperations();
    if (ops.isEmpty) return;

    final isOnline =
        await ConnectivityProvider().isOnline();
    if (!isOnline) return;

    for (final op in ops) {
      final key = op['_key']?.toString();
      final entity = op['entity']?.toString();
      final action = op['action']?.toString();
      final uuid = op['uuid']?.toString();
      final shopId = op['shop_id'];
      final payload =
          op['payload'] is Map
              ? Map<String, dynamic>.from(
                op['payload'] as Map,
              )
              : null;

      if (key == null ||
          entity == null ||
          action == null ||
          uuid == null) {
        continue;
      }

      final table =
          entity == 'service'
              ? 'services'
              : 'service_records';

      try {
        if (action == 'create' && payload != null) {
          await _supabase.from(table).upsert(payload);
        } else if (action == 'update' && payload != null) {
          await _supabase
              .from(table)
              .update(payload)
              .eq('uuid', uuid)
              .eq('shop_id', shopId);
        } else if (action == 'delete') {
          await _supabase
              .from(table)
              .delete()
              .eq('uuid', uuid)
              .eq('shop_id', shopId);
        }
        await _servicesFunc.removePendingSyncOperation(key);
      } catch (e) {
        await mainLocalLog(
          'Pending sync failed for $entity/$uuid: $e',
        );
      }
    }
  }
}
