import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/helpers/appointment_documents.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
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
        await _servicesFunc.removePendingSyncOperation(key);
      } catch (e) {
        await mainLocalLog(
          'Pending sync failed for $entity/$uuid: $e',
        );
      }
    }
  }

  // Every appointment on the orders, invoices and receipts on this
  // device, earliest first.
  List<Appointment> appointments() => appointmentsFrom(
    orders: returnOrdersProvider().orders,
    invoices: returnInvoicesProvider().invoicesMain,
    receipts: returnReceiptProviderSingle().receipts,
  );

  // Brings the appointments on the days [from] to [to] (from then on
  // without [to]) from the server, whenever they were booked. Offline
  // this does nothing: appointments() still has what is on the device.
  Future<void> loadAppointments({
    required DateTime from,
    DateTime? to,
  }) async {
    final orders = returnOrdersProvider();
    await orders.loadAppointmentOrders(shopId(), from: from, to: to);
    await returnInvoicesProvider().loadAppointmentInvoices(
      shopId(),
      from: from,
      to: to,
    );
    await returnReceiptProviderSingle().loadAppointmentReceipts(
      shopId(),
      from: from,
      to: to,
      orderUuids: [
        for (final order in orders.orders)
          if (order.uuid != null &&
              hasAppointmentInDays(order.orderItems, from: from, to: to) &&
              order.orderItems.any(
                (line) =>
                    (line.remainingQuantity ?? line.quantity) <
                    line.quantity,
              ))
            order.uuid!,
      ],
    );
  }

  // -------------------------------------------------------------
  // SOLD SERVICE LINE STATUS
  // -------------------------------------------------------------
  // Sets one sold service line's status, on a receipt
  // ([receiptUuid]), an invoice ([invoiceUuid]) or an order
  // ([orderUuid]). Starts from the latest local copy of the row and
  // saves it through updateReceipt, updateInvoice or updateOrder, so
  // the existing queues sync it. A status change leaves the customer's
  // reward and account entries alone. On an order, cancelling an
  // appointment takes it out of the order's total, and any other
  // status puts it back. Writes an event log entry and returns it.
  Future<ServiceStatusChange> setServiceLineStatus({
    String? receiptUuid,
    String? invoiceUuid,
    String? orderUuid,
    required String lineUuid,
    required String statusKey,
  }) {
    if (!userCanUpdateServiceStatus()) {
      return Future.value(
        const ServiceStatusChange.refused(
          'You need the Update Service Status permission.',
        ),
      );
    }
    return _changeServiceLine(
      receiptUuid: receiptUuid,
      invoiceUuid: invoiceUuid,
      orderUuid: orderUuid,
      lineUuid: lineUuid,
      invoicePaymentError: 'Change the status on the invoice.',
      failedError: 'The status could not be saved.',
      change: (line) {
        final choices = serviceStatusChoices(
          line.serviceUuid,
          isAppointment: line.isAppointment,
        );
        if (choices == null) {
          return (
            error: 'This service was deleted; its status is read-only.',
            message: null,
          );
        }
        if (!choices.any((status) => status.key == statusKey)) {
          return (
            error: 'Not one of this service\'s statuses.',
            message: null,
          );
        }
        // Calling an appointment off, or bringing it back.
        final cancelled = ServiceStatusCatalog.cancelled.key;
        if (line.isAppointment &&
            (statusKey == cancelled || serviceLineSavedStatus(line) == cancelled) &&
            !userCanManageAppointments()) {
          return (
            error: 'You need the Manage Appointments permission.',
            message: null,
          );
        }
        final oldStatus = serviceLineSavedStatus(line);
        setServiceLineSavedStatus(line, statusKey);
        return (
          error: null,
          message: _statusMessage(line, oldStatus, statusKey),
        );
      },
    );
  }

  // Sets who does a sold service ([staff]; null for no one), as
  // setServiceLineStatus sets its status.
  Future<ServiceStatusChange> setServiceLineStaff({
    String? receiptUuid,
    String? invoiceUuid,
    String? orderUuid,
    required String lineUuid,
    required ServiceStaffAssignment? staff,
  }) {
    if (!userCanAssignServiceStaff()) {
      return Future.value(
        const ServiceStatusChange.refused(
          'You need the Assign Service Staff permission.',
        ),
      );
    }
    return _changeServiceLine(
      receiptUuid: receiptUuid,
      invoiceUuid: invoiceUuid,
      orderUuid: orderUuid,
      lineUuid: lineUuid,
      invoicePaymentError: 'Change the staff on the invoice.',
      failedError: 'The staff could not be saved.',
      change: (line) {
        String name(ServiceStaffAssignment? s) =>
            s == null ? 'Unassigned' : (s.staffName ?? 'Staff');
        final oldStaff = line.assignedStaff;
        line.assignedStaff = staff;
        return (
          error: null,
          message:
              'Service Staff Changed: ${serviceLineName(line)}, '
              '${name(oldStaff)} → ${name(staff)}',
        );
      },
    );
  }

  // Moves an appointment to [start], and books it again. The money on
  // its document stays as it is, except that a cancelled appointment
  // on an order counts in the order's total again.
  Future<ServiceStatusChange> rescheduleAppointment({
    String? receiptUuid,
    String? invoiceUuid,
    String? orderUuid,
    required String lineUuid,
    required DateTime start,
    DateTime? end,
  }) {
    if (!userCanManageAppointments()) {
      return Future.value(
        const ServiceStatusChange.refused(
          'You need the Manage Appointments permission.',
        ),
      );
    }
    return _changeServiceLine(
      receiptUuid: receiptUuid,
      invoiceUuid: invoiceUuid,
      orderUuid: orderUuid,
      lineUuid: lineUuid,
      invoicePaymentError: 'Reschedule on the invoice.',
      failedError: 'The new time could not be saved.',
      change: (line) {
        final oldStart = line.scheduledStart;
        line.scheduledStart = start;
        line.scheduledEnd = end;
        setServiceLineSavedStatus(line, ServiceStatusCatalog.booked.key);
        return (
          error: null,
          message:
              'Appointment Rescheduled: ${serviceLineName(line)}, '
              '${oldStart == null ? 'No Time' : appointmentTimeText(oldStart)}'
              ' → ${appointmentTimeText(start)}',
        );
      },
    );
  }

  // Makes [change] to a copy of one service line, then saves its
  // document, queues it for sync and logs the change.
  Future<ServiceStatusChange> _changeServiceLine({
    required String? receiptUuid,
    required String? invoiceUuid,
    required String? orderUuid,
    required String lineUuid,
    required String invoicePaymentError,
    required String failedError,
    required ({String? error, String? message}) Function(
      ServiceLineDetails line,
    )
    change,
  }) async {
    try {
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
          return ServiceStatusChange.refused(invoicePaymentError);
        }
        final changed = _changedLines(latest.getItems(), lineUuid, change);
        if (changed.error != null) {
          return ServiceStatusChange.refused(changed.error!);
        }
        final updated = latest.copyWith(items: changed.lines);
        final saved = await returnReceiptProviderSingle().updateReceipt(
          updated,
          refreshCustomerAccounts: false,
        );
        if (saved == null) {
          return ServiceStatusChange.refused(failedError);
        }
        return await _logServiceLineChange(
          returnEventsLogProvider().receiptAdapter(
            updated,
            [changed.line!.productName],
            2,
            message:
                '${changed.message} '
                '#${SoldServiceLine.onReceipt(updated, changed.line!).number}',
          ),
        );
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
        final changed = _changedLines(latest.getItems(), lineUuid, change);
        if (changed.error != null) {
          return ServiceStatusChange.refused(changed.error!);
        }
        latest.items = changed.lines;
        final saved = await returnInvoicesProvider().updateInvoice(
          invoice: latest,
        );
        if (saved != 1) {
          return ServiceStatusChange.refused(failedError);
        }
        return await _logServiceLineChange(
          returnEventsLogProvider().invoiceAdapter(
            latest,
            [changed.line!.productName],
            2,
            message:
                '${changed.message} '
                '#${SoldServiceLine.onInvoice(latest, changed.line!).number}',
          ),
        );
      }
      if (orderUuid != null) {
        return await _changeOrderLine(
          orderUuid: orderUuid,
          lineUuid: lineUuid,
          failedError: failedError,
          change: change,
        );
      }
      return const ServiceStatusChange.refused('No document given.');
    } catch (e) {
      await mainLocalLog('Error changing service line: $e');
      return ServiceStatusChange.refused(failedError);
    }
  }

  Future<ServiceStatusChange> _changeOrderLine({
    required String orderUuid,
    required String lineUuid,
    required String failedError,
    required ({String? error, String? message}) Function(
      ServiceLineDetails line,
    )
    change,
  }) async {
    final latest =
        OrdersFunc()
            .getOrders()
            .where((order) => order.uuid == orderUuid)
            .firstOrNull;
    if (latest == null) {
      return const ServiceStatusChange.refused('Order not found.');
    }
    final lines =
        latest.orderItems.map((line) => line.copyWith()).toList();
    final line =
        lines.where((line) => line.uuid == lineUuid).firstOrNull;
    if (line == null || !line.isServiceLine) {
      return const ServiceStatusChange.refused('Line not found.');
    }
    // Once delivered, the receipt's line has the status and staff.
    if (isDeliveredOrderLine(line)) {
      return const ServiceStatusChange.refused(
        'This service was delivered. Change it on its receipt.',
      );
    }
    final result = change(line);
    if (result.error != null) {
      return ServiceStatusChange.refused(result.error!);
    }
    final updated = latest.copyWith(orderItems: lines)
      ..recountTotal(before: latest.orderItems);
    final saved = await returnOrdersProvider().updateOrder(order: updated);
    if (saved != 1) return ServiceStatusChange.refused(failedError);
    await returnSalesProvider().refreshOrderCart(orderUuid);
    return _logServiceLineChange(
      TempEventLogClass(
        shopId: shopId(),
        tableName: 'orders',
        title: line.productName,
        event: 'updated',
        message: '${result.message} #${updated.number}',
        staffName: returnUserProviderSingle().currentUserMain!.name,
        departmentName:
            returnDepartmentProvider().currentDepartment()?.name,
        departmentUuid:
            returnDepartmentProvider().currentDepartment()?.uuid,
        amount: updated.total,
      ),
    );
  }

  Future<ServiceStatusChange> _logServiceLineChange(
    TempEventLogClass log,
  ) async {
    await returnEventsLogProvider().createLog(log);
    returnData().syncData();
    notifyListeners();
    return ServiceStatusChange.saved(log);
  }

  // [lines] copied, with [change] made to the service line
  // [lineUuid], or why it can't be.
  ({
    List<TempProductSaleRecord> lines,
    TempProductSaleRecord? line,
    String? message,
    String? error,
  })
  _changedLines(
    List<TempProductSaleRecord> lines,
    String lineUuid,
    ({String? error, String? message}) Function(ServiceLineDetails line)
    change,
  ) {
    final index = lines.indexWhere((line) => line.uuid == lineUuid);
    String? error;
    if (index < 0) {
      error = 'Line not found.';
    } else if (!lines[index].isServiceLine || lines[index].isVoid == true) {
      error = 'Not a sold service line.';
    }
    if (error != null) {
      return (lines: lines, line: null, message: null, error: error);
    }
    final copied = [for (final line in lines) line.copy()];
    final result = change(copied[index]);
    if (result.error != null) {
      return (lines: lines, line: null, message: null, error: result.error);
    }
    return (
      lines: copied,
      line: copied[index],
      message: result.message,
      error: null,
    );
  }

  String _statusMessage(
    ServiceLineDetails line,
    String? oldStatus,
    String newStatus,
  ) {
    String label(String? key) =>
        key == null
            ? 'No Status'
            : serviceStatusDefinition(key, line.serviceUuid).label;
    return 'Service Status Changed: ${serviceLineName(line)}, '
        '${label(oldStatus)} → ${label(newStatus)}';
  }
}
