import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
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

  void clearServices() {
    _services = [];
    clearServiceFilters();
  }

  List<ServiceModel> get filteredServices {
    // Services behave like products: filtered by department only,
    // never hidden based on who created them.
    return servicesInCurrentDepartment.where((service) {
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

  /// Services in the current department, by the same rule as
  /// [DataProvider.productList] (unassigned services always show).
  List<ServiceModel> get servicesInCurrentDepartment {
    return _services.where((s) {
      return returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuids: s.effectiveDepartmentUuids,
        includeUnassignedWhenDeptSelected: true,
      );
    }).toList();
  }

  /// Loads the shop's services from the device only.
  Future<void> loadServicesOffline(int shopId) async {
    _services = _servicesFunc.getServices(shopId);
    notifyListeners();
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
      _keepPendingServices(shopId, remoteServices);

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

  // Changes that haven't uploaded yet win over the server's list: this
  // device's services still waiting are put in [remote], deleted ones
  // taken out.
  void _keepPendingServices(int shopId, List<ServiceModel> remote) {
    final pending = _servicesFunc.pendingServiceActions();
    if (pending.isEmpty) return;
    remote.removeWhere((s) => pending.containsKey(s.uuid));
    remote.addAll(
      _servicesFunc
          .getServices(shopId)
          .where(
            (s) => pending.containsKey(s.uuid) && pending[s.uuid] != 'delete',
          ),
    );
    remote.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  // True when [uuid] has a change waiting to upload. A new change is then
  // queued behind it, even online, so they reach the server in order.
  bool _hasPendingChange(String uuid) =>
      _servicesFunc.pendingServiceActions().containsKey(uuid);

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
      // The first sale status is where a sale starts: keep catalogue order.
      service.allowedStatuses = ServiceStatusCatalog.inCatalogOrder(
        service.allowedStatuses,
      );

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

  // Add Service's "Add Multiple": each service is created exactly as a
  // single one (createService). Returns the uuids that failed, so the
  // page can keep only those for a retry.
  Future<List<String>> createServices(List<ServiceModel> services) async {
    final failed = <String>[];
    for (final service in services) {
      if (!await createService(service)) failed.add(service.uuid);
    }
    return failed;
  }

  Future<bool> updateService(ServiceModel service) async {
    try {
      if (!service.pricingConfig.isValid) {
        await mainLocalLog(
          'Invalid pricing configuration for service ${service.name}',
        );
        return false;
      }
      // The first sale status is where a sale starts: keep catalogue order.
      service.allowedStatuses = ServiceStatusCatalog.inCatalogOrder(
        service.allowedStatuses,
      );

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
      if (isOnline && !_hasPendingChange(service.uuid)) {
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
        if (isOnline) await syncPendingOperations();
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
    String? unavailableReason,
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
    service.unavailableReason =
        status == ServiceStatus.unavailable
            ? (unavailableReason?.trim().isEmpty == true
                ? null
                : unavailableReason?.trim())
            : null;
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
      if (isOnline && !_hasPendingChange(serviceUuid)) {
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
        if (isOnline) await syncPendingOperations();
      }
      return true;
    } catch (e) {
      await mainLocalLog('Error deleting service: $e');
      return false;
    }
  }

  /// Removes queued 'service_record' entries: service records are no
  /// longer used, so they are discarded rather than replayed.
  Future<int> discardServiceRecordOperations() async {
    var discarded = 0;
    for (final op in _servicesFunc.getPendingSyncOperations()) {
      if (op['entity']?.toString() != 'service_record') continue;
      final key = op['_key']?.toString();
      if (key == null) continue;
      await _servicesFunc.removePendingSyncOperation(key);
      discarded++;
      await mainLocalLog(
        'Discarded queued service_record ${op['action']} for ${op['uuid']}: service records are no longer used',
      );
    }
    return discarded;
  }

  /// Replays queued offline service mutations to Supabase.
  Future<void> syncPendingOperations() async {
    await discardServiceRecordOperations();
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
          entity != 'service' ||
          action == null ||
          uuid == null) {
        continue;
      }

      const table = 'services';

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
        await _servicesFunc.removePendingSyncOperation(
          key,
          uploaded: op['_raw']?.toString(),
        );
      } catch (e) {
        await mainLocalLog(
          'Pending sync failed for $entity/$uuid: $e',
        );
      }
    }
  }

  // -------------------------------------------------------------
  // SOLD SERVICE LINE STATUS
  // -------------------------------------------------------------
  // Sets one sold service line's status, on a receipt
  // ([receiptUuid]) or an invoice ([invoiceUuid]). Starts from the
  // latest local copy of the row and saves it through updateReceipt
  // or updateInvoice, so the existing queues sync it
  // (updateReceiptsSync, updateInvoicesSync). A status change leaves
  // the customer's reward and account entries alone. Writes an event
  // log entry and returns it.
  Future<ServiceStatusChange> setServiceLineStatus({
    String? receiptUuid,
    String? invoiceUuid,
    required String lineUuid,
    required String statusKey,
  }) async {
    try {
      if (!userCanUpdateServiceStatus()) {
        return const ServiceStatusChange.refused(
          'You need the Update Service Status permission.',
        );
      }
      if (receiptUuid != null) {
        final latest =
            MainReceiptFunc().getSingleReceipt(uuid: receiptUuid) ??
            returnReceiptProviderSingle().receipts
                .where((r) => r.uuid == receiptUuid)
                .firstOrNull;
        if (latest == null) {
          return const ServiceStatusChange.refused('Receipt not found.');
        }
        if (isInvoicePaymentReceipt(latest)) {
          return const ServiceStatusChange.refused(
            'Change the status on the invoice.',
          );
        }
        final change = _changedLines(
          latest.getItems(),
          lineUuid,
          statusKey,
        );
        if (change.error != null) {
          return ServiceStatusChange.refused(change.error!);
        }
        final updated = latest.copyWith(items: change.lines);
        final saved = await returnReceiptProviderSingle().updateReceipt(
          updated,
          refreshCustomerAccounts: false,
        );
        if (saved == null) {
          return const ServiceStatusChange.refused(
            'The status could not be saved.',
          );
        }
        final log = returnEventsLogProvider().receiptAdapter(
          updated,
          [change.line!.productName],
          2,
          message: _statusMessage(
            change.line!,
            change.oldStatus,
            statusKey,
            SoldServiceLine.onReceipt(updated, change.line!).number,
          ),
        );
        await returnEventsLogProvider().createLog(log);
        returnData().syncData();
        notifyListeners();
        return ServiceStatusChange.saved(log);
      }
      if (invoiceUuid != null) {
        final latest =
            InvoicesFunc()
                .getInvoices()
                .where((invoice) => invoice.uuid == invoiceUuid)
                .firstOrNull;
        if (latest == null) {
          return const ServiceStatusChange.refused('Invoice not found.');
        }
        final change = _changedLines(
          latest.getItems(),
          lineUuid,
          statusKey,
        );
        if (change.error != null) {
          return ServiceStatusChange.refused(change.error!);
        }
        latest.items = change.lines;
        final saved = await returnInvoicesProvider().updateInvoice(
          invoice: latest,
        );
        if (saved != 1) {
          return const ServiceStatusChange.refused(
            'The status could not be saved.',
          );
        }
        final log = returnEventsLogProvider().invoiceAdapter(
          latest,
          [change.line!.productName],
          2,
          message: _statusMessage(
            change.line!,
            change.oldStatus,
            statusKey,
            SoldServiceLine.onInvoice(latest, change.line!).number,
          ),
        );
        await returnEventsLogProvider().createLog(log);
        returnData().syncData();
        notifyListeners();
        return ServiceStatusChange.saved(log);
      }
      return const ServiceStatusChange.refused('No document given.');
    } catch (e) {
      await mainLocalLog('Error changing service status: $e');
      return const ServiceStatusChange.refused(
        'The status could not be saved.',
      );
    }
  }

  // [lines] copied, with the service line [lineUuid] at [statusKey],
  // or why it can't be.
  ({
    List<TempProductSaleRecord> lines,
    TempProductSaleRecord? line,
    String? oldStatus,
    String? error,
  })
  _changedLines(
    List<TempProductSaleRecord> lines,
    String lineUuid,
    String statusKey,
  ) {
    final index = lines.indexWhere((line) => line.uuid == lineUuid);
    if (index < 0) {
      return (lines: lines, line: null, oldStatus: null, error: 'Line not found.');
    }
    final current = lines[index];
    if (!current.isServiceLine || current.isVoid == true) {
      return (
        lines: lines,
        line: null,
        oldStatus: null,
        error: 'Not a sold service line.',
      );
    }
    final choices = serviceStatusChoices(current.serviceUuid);
    if (choices == null) {
      return (
        lines: lines,
        line: null,
        oldStatus: null,
        error: 'This service was deleted; its status is read-only.',
      );
    }
    if (!choices.any((status) => status.key == statusKey)) {
      return (
        lines: lines,
        line: null,
        oldStatus: null,
        error: 'Not one of this service\'s statuses.',
      );
    }
    final copied = [
      for (var i = 0; i < lines.length; i++)
        i == index
            ? lines[i].copy(serviceStatus: statusKey)
            : lines[i].copy(),
    ];
    return (
      lines: copied,
      line: copied[index],
      oldStatus: current.serviceStatus,
      error: null,
    );
  }

  String _statusMessage(
    TempProductSaleRecord line,
    String? oldStatus,
    String newStatus,
    String number,
  ) {
    String label(String? key) =>
        key == null
            ? 'No Status'
            : serviceStatusDefinition(key, line.serviceUuid).label;
    return 'Service Status Changed: ${line.productName}, '
        '${label(oldStatus)} → ${label(newStatus)} #$number';
  }
}
