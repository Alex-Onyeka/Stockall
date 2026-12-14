import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_customer_account_receipts/customer_account_receipts.dart';
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart' show roundMoney;
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/helpers/appointment_documents.dart';
import 'package:stockall/local_database/customer_account_receipts/customer_account_receipts_func.dart';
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

  static String _formatUserName(TempUserClass user) =>
      serviceStaffFullName(user.name, user.lastName);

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
  // status puts it back. On an invoice, calling off a service nothing
  // was paid for takes it out of the total; money paid for it stays
  // until it is settled (settleServiceLine). Booking a settled service
  // again charges it in full again. Writes an event log entry and
  // returns it.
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
        final error = _statusError(line, statusKey);
        if (error != null) return (error: error, message: null);
        final oldStatus = serviceLineSavedStatus(line);
        setServiceLineSavedStatus(line, statusKey);
        return (
          error: null,
          message: _statusMessage(line, oldStatus, statusKey),
        );
      },
    );
  }

  // Why [line] can't be set to [statusKey], or null.
  String? _statusError(ServiceLineDetails line, String statusKey) {
    final choices = serviceStatusChoices(
      line.serviceUuid,
      isAppointment: line.isAppointment,
    );
    if (choices == null) {
      return 'This service was deleted; its status is read-only.';
    }
    if (!choices.any((status) => status.key == statusKey)) {
      return 'Not one of this service\'s statuses.';
    }
    // Calling an appointment off, or bringing it back.
    final cancelled = ServiceStatusCatalog.cancelled.key;
    if (line.isAppointment &&
        (statusKey == cancelled || serviceLineSavedStatus(line) == cancelled) &&
        !userCanManageAppointments()) {
      return 'You need the Manage Appointments permission.';
    }
    return null;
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
        if (latest.isServiceRefund) {
          return const ServiceStatusChange.refused(
            'This is a refund. Change the service on the sale it was for.',
          );
        }
        if (isInvoicePaymentReceipt(latest)) {
          return ServiceStatusChange.refused(invoicePaymentError);
        }
        final changed = _changedLines(latest.getItems(), lineUuid, change);
        if (changed.error != null) {
          return ServiceStatusChange.refused(changed.error!);
        }
        final reopenError = _reopenReceiptLine(changed.line!);
        if (reopenError != null) {
          return ServiceStatusChange.refused(reopenError);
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
        // The invoice's total may change with it.
        if (changed.line!.isSettled !=
            isCalledOffStatus(changed.line!.serviceStatus)) {
          final openError = _openInCartError(invoiceUuid: invoiceUuid);
          if (openError != null) return ServiceStatusChange.refused(openError);
        }
        latest.items = changed.lines;
        // Whether anything was paid for it decides what happens next.
        if (isCalledOffStatus(changed.line!.serviceStatus) &&
            !changed.line!.isSettled) {
          await returnReceiptProviderSingle().loadReceiptsForInvoices([
            invoiceUuid,
          ]);
        }
        _recountInvoiceLine(latest, changed.line!);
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

  // -------------------------------------------------------------
  // SETTLING THE MONEY ON A SERVICE THAT WAS CALLED OFF
  // -------------------------------------------------------------

  // A receipt's service booked again. What the shop kept simply counts
  // as paid again; money that went back can't be taken back here.
  String? _reopenReceiptLine(TempProductSaleRecord line) {
    final settlement = line.settlement;
    if (settlement == null || isCalledOffStatus(line.serviceStatus)) {
      return null;
    }
    if (settlement.gaveBack) {
      return 'The money for this service was given back, so it can\'t be '
          'booked again here. Make a new booking, or undo the settlement.';
    }
    line.serviceSettlement = settlement.reopened().toJson();
    return null;
  }

  // An invoice's service after its status changed: booked again, it is
  // charged in full; called off with nothing paid for it, not at all.
  void _recountInvoiceLine(TempInvoice invoice, TempProductSaleRecord line) {
    if (!isCalledOffStatus(line.serviceStatus)) {
      reopenInvoiceLine(invoice, line);
      return;
    }
    if (line.isSettled) return;
    final quote = _invoiceQuote(invoice, line);
    if (quote.hasMoney) return;
    settleInvoiceLine(
      invoice,
      line,
      _settlement(
        line,
        choice: SettlementChoice.unpaid,
        onInvoice: true,
        quote: quote,
        bankShare: invoiceBankShare(invoice),
      ),
    );
  }

  SettlementQuote _invoiceQuote(
    TempInvoice invoice,
    TempProductSaleRecord line,
  ) => invoiceSettlementQuote(
    invoice,
    line,
    // A refund left by a settlement that didn't finish isn't counted: it
    // is the one being settled.
    paid: invoicePaid(
      invoice,
      returnReceiptProviderSingle().receipts.where(
        (receipt) =>
            receipt.uuid !=
            settlementReceiptUuid(
              documentUuid: invoice.uuid ?? '',
              lineUuid: line.uuid ?? '',
              attempt: line.nextSettlementAttempt,
            ),
      ),
    ),
  );

  ServiceSettlement _settlement(
    TempProductSaleRecord line, {
    required SettlementChoice choice,
    required bool onInvoice,
    required SettlementQuote quote,
    double returned = 0,
    String? method,
    String? receiptUuid,
    String? previousStatus,
    double? bankShare,
  }) => ServiceSettlement(
    attempt: line.nextSettlementAttempt,
    choice: choice,
    onInvoice: onInvoice,
    full: quote.full,
    paid: quote.paid,
    returned: returned,
    kept: roundMoney(quote.paid - returned),
    method: method,
    receiptUuid: receiptUuid,
    previousStatus: previousStatus,
    bankShare: bankShare,
    at: DateTime.now(),
    byUuid: currentUser().userId,
    byName: serviceStaffFullName(currentUser().name, currentUser().lastName),
  );

  // Saving a cart opened before the settlement would undo it, but not
  // its refund.
  String? _openInCartError({String? invoiceUuid, String? receiptUuid}) {
    final open = returnSalesProvider().mainCartQueue
        .expand((main) => main.cartQueue)
        .any(
          (cart) =>
              (invoiceUuid != null && cart.invoiceUuidEdit == invoiceUuid) ||
              (receiptUuid != null && cart.receiptUuidEdit == receiptUuid),
        );
    return open
        ? 'This ${invoiceUuid != null ? 'invoice' : 'receipt'} is open in a '
            'cart. Save it or clear that cart first.'
        : null;
  }

  TempMainReceipt? _receiptHere(String? uuid) =>
      uuid == null
          ? null
          : MainReceiptFunc().getSingleReceipt(uuid: uuid) ??
              returnReceiptProviderSingle().receipts
                  .where((r) => r.uuid == uuid)
                  .firstOrNull;

  TempInvoice? _invoiceHere(String? uuid) =>
      uuid == null
          ? null
          : InvoicesFunc()
              .getInvoices()
              .where((invoice) => invoice.uuid == uuid)
              .firstOrNull;

  // The money on a service as saved now, or null when the document or
  // the line isn't here or can't be settled (an invoice's payment
  // receipt). Reads an invoice's older payments from the server first.
  Future<SettlementQuote?> settlementQuote({
    String? receiptUuid,
    String? invoiceUuid,
    required String lineUuid,
  }) async {
    if (invoiceUuid != null) {
      await returnReceiptProviderSingle().loadReceiptsForInvoices([
        invoiceUuid,
      ]);
    }
    return settlementQuoteHere(
      receiptUuid: receiptUuid,
      invoiceUuid: invoiceUuid,
      lineUuid: lineUuid,
    );
  }

  // The same, from what is on this device.
  SettlementQuote? settlementQuoteHere({
    String? receiptUuid,
    String? invoiceUuid,
    required String lineUuid,
  }) {
    final receipt = _receiptHere(receiptUuid);
    final invoice = _invoiceHere(invoiceUuid);
    final line = savedServiceLine(
      receiptUuid: receiptUuid,
      invoiceUuid: invoiceUuid,
      lineUuid: lineUuid,
    );
    if (line == null || (invoice == null && _paysInvoice(receipt!))) {
      return null;
    }
    return invoice != null
        ? _invoiceQuote(invoice, line)
        : receiptSettlementQuote(receipt!, line);
  }

  // A service line as saved on its receipt or invoice.
  TempProductSaleRecord? savedServiceLine({
    String? receiptUuid,
    String? invoiceUuid,
    required String lineUuid,
  }) => (_invoiceHere(invoiceUuid)?.getItems() ??
          _receiptHere(receiptUuid)?.getItems() ??
          const <TempProductSaleRecord>[])
      .where((line) => line.uuid == lineUuid && line.isServiceLine)
      .firstOrNull;

  // Who the document's money would go back to.
  ({String? uuid, String? name}) settlementCustomer({
    String? receiptUuid,
    String? invoiceUuid,
  }) {
    final invoice = _invoiceHere(invoiceUuid);
    final receipt = _receiptHere(receiptUuid);
    return (
      uuid: invoice?.customerUuid ?? receipt?.customerUuid,
      name: invoice?.customerName ?? receipt?.customerName,
    );
  }

  // Not a sale of its own: its services are settled on their invoice.
  bool _paysInvoice(TempMainReceipt receipt) =>
      receipt.isServiceRefund || isInvoicePaymentReceipt(receipt);

  // Why [choice] can't be used for this document, or null. Shown beside
  // the greyed-out choice, and checked again when saving.
  String? settlementChoiceError(
    SettlementChoice choice, {
    required String? customerUuid,
  }) {
    switch (choice) {
      case SettlementChoice.refund:
        return authorization(authorized: Authorizations().makeRefund)
            ? null
            : 'You need the Make Refund permission.';
      case SettlementChoice.account:
        if (customerUuid == null || customerUuid.isEmpty) {
          return 'This sale has no saved customer.';
        }
        // Their balance couldn't be changed.
        if (!returnCustomersSingle().customers.any(
          (customer) => customer.uuid == customerUuid,
        )) {
          return 'The customer isn\'t on this device.';
        }
        if (returnShopProvider().userShop()?.manageCustomerAccount != true ||
            !GeneralSettingsAuthAction().manageCustomersAccountAndPoints(
              context: null,
            )) {
          return 'Customer accounts are off for this shop.';
        }
        return authorization(
              authorized: Authorizations().creditCustomersAccount,
            )
            ? null
            : 'You need the Credit Customers Account permission.';
      case SettlementChoice.kept:
      case SettlementChoice.unpaid:
        return null;
    }
  }

  // The department a document's refund goes to: its own, or the current
  // one when it has none.
  ({String? uuid, String? name}) settlementDepartment({
    String? receiptUuid,
    String? invoiceUuid,
  }) {
    if (returnShopProvider().userShop()?.manageDepartments != true) {
      return (uuid: null, name: null);
    }
    final invoice = _invoiceHere(invoiceUuid);
    final receipt = _receiptHere(receiptUuid);
    final uuid = invoice?.departmentUuidNew ?? receipt?.departmentUuidNew;
    if (uuid != null && uuid.isNotEmpty) {
      return (
        uuid: uuid,
        name: invoice?.departmentName ?? receipt?.departmentName,
      );
    }
    final current = returnDepartmentProvider().currentDepartment();
    return (uuid: current?.uuid, name: current?.name);
  }

  // The session record types a choice writes: business must be open for
  // them.
  List<String> settlementRecordTypes(SettlementChoice choice) => [
    if (choice.givesBack) BusinessSessionRecordTypes.receipts,
    if (choice == SettlementChoice.account)
      BusinessSessionRecordTypes.customerAccountReceipts,
  ];

  // Moving money to an account needs a connection: two devices that are
  // both offline could each credit the customer. Tests replace these.
  Future<bool> Function()? settlementOnlineCheck;
  Future<bool> Function(String receiptUuid)? settlementOnServerCheck;

  Future<bool> _isOnServer(String receiptUuid) async {
    final check = settlementOnServerCheck;
    if (check != null) return check(receiptUuid);
    final row =
        await _supabase
            .from('receipts')
            .select('uuid')
            .eq('uuid', receiptUuid)
            .maybeSingle();
    return row != null;
  }

  // Lines being settled now, so a second tap does nothing.
  final Set<String> _settling = {};

  // Settles the money on a service line of a receipt or invoice, as
  // staff chose ([request]). With [statusKey], also calls the service
  // off, in the same save; without it the line must be called off
  // already.
  //
  // Money going back is saved first, as a refund receipt of its own (and
  // the customer's credit), then the line. If the app stops in between,
  // settling again finds the same receipt: its id is worked out from the
  // line. If the line can't be saved, the refund is taken back.
  Future<ServiceStatusChange> settleServiceLine({
    String? receiptUuid,
    String? invoiceUuid,
    required String lineUuid,
    String? statusKey,
    required SettlementRequest request,
  }) async {
    ServiceStatusChange refuse(String error) =>
        ServiceStatusChange.refused(error);
    if (!userCanUpdateServiceStatus()) {
      return refuse('You need the Update Service Status permission.');
    }
    final openError = _openInCartError(
      invoiceUuid: invoiceUuid,
      receiptUuid: receiptUuid,
    );
    if (openError != null) return refuse(openError);
    if (!_settling.add(lineUuid)) return refuse('This is being saved already.');
    TempMainReceipt? refund;
    var refundIsNew = false;
    try {
      final quote = await settlementQuote(
        receiptUuid: receiptUuid,
        invoiceUuid: invoiceUuid,
        lineUuid: lineUuid,
      );
      final invoice = _invoiceHere(invoiceUuid);
      final receipt = invoice == null ? _receiptHere(receiptUuid) : null;
      if (quote == null || (invoice == null && receipt == null)) {
        return refuse('This service could not be found.');
      }
      final customerUuid = invoice?.customerUuid ?? receipt?.customerUuid;

      String? oldStatus;
      final changed = _changedLines(
        invoice?.getItems() ?? receipt!.getItems(),
        lineUuid,
        (line) {
          if (line.isSettled) {
            return (
              error: 'The money for this service was settled already.',
              message: null,
            );
          }
          oldStatus = serviceLineSavedStatus(line);
          if (statusKey != null) {
            final error = _statusError(line, statusKey);
            if (error != null) return (error: error, message: null);
            setServiceLineSavedStatus(line, statusKey);
          }
          if (!isCalledOffStatus(serviceLineSavedStatus(line))) {
            return (
              error: 'Only a cancelled service can be settled.',
              message: null,
            );
          }
          return (
            error: null,
            message:
                statusKey == null || statusKey == oldStatus
                    ? 'Service Settled: ${serviceLineName(line)}'
                    : _statusMessage(line, oldStatus, statusKey),
          );
        },
      );
      if (changed.error != null) return refuse(changed.error!);
      final line = changed.line!;

      var choice = request.choice;
      var returned = 0.0;
      if (!quote.hasMoney) {
        choice = SettlementChoice.unpaid;
      } else if (choice.givesBack) {
        returned = request.amount ?? quote.paid;
        final error =
            settlementChoiceError(choice, customerUuid: customerUuid) ??
            settlementAmountError(returned, quote);
        if (error != null) return refuse(error);
        if (returned > quote.paid) returned = quote.paid;
      }

      final number =
          invoice != null
              ? SoldServiceLine.onInvoice(invoice, line).number
              : SoldServiceLine.onReceipt(receipt!, line).number;
      var method =
          choice == SettlementChoice.account
              ? PaymentMethods.account
              : request.method ?? PaymentMethods.cash;
      String money(double amount) =>
          '${returnShopProvider().userShop()?.currency ?? ''}'
          '${formatLargeNumberDouble(amount)}';
      if (returned > 0) {
        final department = settlementDepartment(
          receiptUuid: receiptUuid,
          invoiceUuid: invoiceUuid,
        );
        final sessions = returnBusinessSessionProviderSingle();
        for (final type in settlementRecordTypes(choice)) {
          if (!sessions.canCreateRecord(type, department.uuid)) {
            return refuse('Open business before giving money back.');
          }
        }
        final refundUuid = settlementReceiptUuid(
          documentUuid: invoice?.uuid ?? receipt!.uuid!,
          lineUuid: lineUuid,
          attempt: line.nextSettlementAttempt,
        );
        // A receipt left by a settlement that didn't finish is the one
        // to finish, as it was made.
        refund = _receiptHere(refundUuid);
        refundIsNew = refund == null;
        if (refund != null) {
          returned = -refund.getTotalRevenue();
          method = refund.paymentMethod;
          choice = ServiceRefundSource.of(refund)?.choice ?? choice;
        }
        if (choice == SettlementChoice.account) {
          if (!await (settlementOnlineCheck ??
              ConnectivityProvider().isOnline)()) {
            return refuse(
              'Moving money to a customer\'s account needs an internet '
              'connection. Connect and try again, or refund it.',
            );
          }
          if (refundIsNew && await _isOnServer(refundUuid)) {
            return refuse(
              'This was settled on another device. Refresh to see it.',
            );
          }
        }
        refund ??= await returnReceiptProviderSingle().createReceipt(
          buildServiceRefundReceipt(
            line: line,
            receipt: receipt,
            invoice: invoice,
            number: number,
            choice: choice,
            quote: quote,
            amount: returned,
            method: method,
            uuid: refundUuid,
            createdAt: DateTime.now(),
            staffId: currentUser().userId!,
            staffName: serviceStaffFullName(
              currentUser().name,
              currentUser().lastName,
            ),
            departmentUuid: department.uuid,
            departmentName: department.name,
            selectedBank: request.bank,
            comment: '${calledOffLabel(line.serviceStatus)}: '
                '${serviceLineName(line)}',
          ),
        );
        if (refund == null) {
          return refuse('The refund could not be saved. Please try again.');
        }
        if (choice == SettlementChoice.account &&
            _creditsOf(refundUuid).isEmpty) {
          final credit = await returnCustomerAccountReceiptsProvider()
              .createCustomerAccountReceipts(
                customerAccountReceipt: CustomerAccountReceipts(
                  receiptUuid: refundUuid,
                  isBalance: true,
                  isAdd: true,
                  amount: returned,
                  customerName: refund.customerName,
                  customerUuid: customerUuid,
                  comment: refund.comment,
                  sessionUuid: sessions.activeSessionUuidForNewRecord(
                    BusinessSessionRecordTypes.customerAccountReceipts,
                    department.uuid,
                  ),
                ),
              );
          if (credit == null) {
            await _takeBackRefund(refund, isNew: refundIsNew);
            return refuse(
              'The customer\'s account could not be credited. '
              'Please try again.',
            );
          }
        }
      }

      final settlement = _settlement(
        line,
        choice: choice,
        onInvoice: invoice != null,
        quote: quote,
        returned: returned,
        method: returned > 0 ? method : null,
        receiptUuid: refund?.uuid,
        previousStatus: oldStatus,
        bankShare: invoice == null ? null : invoiceBankShare(invoice),
      );
      final saved = await _saveSettledDocument(
        invoice: invoice,
        receipt: receipt,
        lines: changed.lines,
        apply: () {
          if (invoice != null) {
            settleInvoiceLine(invoice, line, settlement);
          } else {
            line.serviceSettlement = settlement.toJson();
          }
        },
      );
      if (saved == null) {
        if (refund != null) await _takeBackRefund(refund, isNew: refundIsNew);
        return refuse('The settlement could not be saved. Please try again.');
      }
      if (refund != null) {
        await returnReceiptProviderSingle().loadReceiptsOffline(shopId());
      }
      final done = [
        if (returned > 0)
          choice == SettlementChoice.account
              ? '${money(returned)} Moved to Customer\'s Account'
              : '${money(returned)} Refunded ($method)',
        if (settlement.kept > 0) '${money(settlement.kept)} Kept',
        if (choice == SettlementChoice.unpaid) 'Nothing Paid',
      ].join(', ');
      return await _logServiceLineChange(
        saved('${changed.message}, $done #$number', line.productName),
      );
    } catch (e) {
      await mainLocalLog('Error settling service: $e');
      if (refund != null) {
        try {
          await _takeBackRefund(refund, isNew: refundIsNew);
        } catch (e) {
          await mainLocalLog('Error taking back a refund: $e');
        }
      }
      return refuse('The settlement could not be saved. Please try again.');
    } finally {
      _settling.remove(lineUuid);
    }
  }

  // Saves a receipt's or invoice's lines after [apply]. Returns how to
  // log the change, or null when it wasn't saved: the invoice, which is
  // the device's own copy, is then put back as it was.
  Future<TempEventLogClass Function(String message, String name)?>
  _saveSettledDocument({
    required TempInvoice? invoice,
    required TempMainReceipt? receipt,
    required List<TempProductSaleRecord> lines,
    required void Function() apply,
  }) async {
    if (invoice != null) {
      final before = (
        items: invoice.items,
        bank: invoice.bank,
        cash: invoice.cashAlt,
        subtotal: invoice.originalCost,
        entries: invoice.paymentEntries,
      );
      invoice.items = lines;
      apply();
      if (await returnInvoicesProvider().updateInvoice(invoice: invoice) !=
          1) {
        invoice
          ..items = before.items
          ..bank = before.bank
          ..cashAlt = before.cash
          ..originalCost = before.subtotal
          ..paymentEntries = before.entries;
        return null;
      }
      return (message, name) => returnEventsLogProvider().invoiceAdapter(
        invoice,
        [name],
        2,
        message: message,
      );
    }
    apply();
    final updated = receipt!.copyWith(items: lines);
    final saved = await returnReceiptProviderSingle().updateReceipt(
      updated,
      refreshCustomerAccounts: false,
    );
    if (saved == null) return null;
    return (message, name) => returnEventsLogProvider().receiptAdapter(
      updated,
      [name],
      2,
      message: message,
    );
  }

  List<CustomerAccountReceipts> _creditsOf(String receiptUuid) {
    bool isIts(CustomerAccountReceipts entry) =>
        entry.receiptUuid == receiptUuid && entry.isBalance == true;
    final loaded =
        returnCustomerAccountReceiptsProvider().customerAccountReceipts
            .where(isIts)
            .toList();
    return loaded.isNotEmpty
        ? loaded
        : CustomerAccountReceiptsFunc()
            .getCustomerAccountReceipts()
            .where(isIts)
            .toList();
  }

  // Deletes a refund receipt, with the customer's credit.
  Future<void> _takeBackRefund(
    TempMainReceipt refund, {
    bool isNew = true,
  }) async {
    if (!isNew) return;
    await returnReceiptProviderSingle().deleteReceiptWithoutUpdatingInventory(
      receipt: refund,
    );
  }

  bool userCanUndoSettlement() =>
      authorization(authorized: Authorizations().deleteSale);

  // Undoes a settlement: deletes the refund receipt and the customer's
  // credit, charges the service in full again, and puts back the status
  // it had before. Refused when the customer has spent the credit.
  Future<ServiceStatusChange> undoSettlement({
    String? receiptUuid,
    String? invoiceUuid,
    required String lineUuid,
  }) async {
    ServiceStatusChange refuse(String error) =>
        ServiceStatusChange.refused(error);
    if (!userCanUndoSettlement()) {
      return refuse('You need the Delete Sales permission.');
    }
    final openError = _openInCartError(
      invoiceUuid: invoiceUuid,
      receiptUuid: receiptUuid,
    );
    if (openError != null) return refuse(openError);
    if (!_settling.add(lineUuid)) return refuse('This is being saved already.');
    try {
      final invoice = _invoiceHere(invoiceUuid);
      final receipt = invoice == null ? _receiptHere(receiptUuid) : null;
      if (invoice == null && receipt == null) {
        return refuse('This service could not be found.');
      }
      ServiceSettlement? settlement;
      final changed = _changedLines(
        invoice?.getItems() ?? receipt!.getItems(),
        lineUuid,
        (line) {
          settlement = line.settlement;
          if (settlement == null) {
            return (error: 'There is nothing to undo.', message: null);
          }
          return (
            error: null,
            message: 'Settlement Undone: ${serviceLineName(line)}',
          );
        },
      );
      if (changed.error != null) return refuse(changed.error!);
      final line = changed.line!;

      TempMainReceipt? refund;
      if (settlement!.receiptUuid != null) {
        refund = _receiptHere(settlement!.receiptUuid);
        if (refund == null) {
          await returnReceiptProviderSingle().loadSingleReceipt(
            uuid: settlement!.receiptUuid!,
          );
          refund = _receiptHere(settlement!.receiptUuid);
        }
        if (refund == null) {
          return refuse(
            'Its refund receipt isn\'t on this device. Connect to the '
            'internet and try again.',
          );
        }
        final error = _creditSpentError(refund);
        if (error != null) return refuse(error);
      }

      final saved = await _saveSettledDocument(
        invoice: invoice,
        receipt: receipt,
        lines: changed.lines,
        apply: () {
          if (invoice != null) {
            reopenInvoiceLine(invoice, line);
          } else {
            line.serviceSettlement = settlement!.reopened().toJson();
          }
          final previous = settlement!.previousStatus;
          if (previous != null) setServiceLineSavedStatus(line, previous);
        },
      );
      if (saved == null) {
        return refuse('The settlement could not be undone. Please try again.');
      }
      if (refund != null) await _takeBackRefund(refund);
      return await _logServiceLineChange(
        saved(
          '${changed.message} #${invoice != null ? SoldServiceLine.onInvoice(invoice, line).number : SoldServiceLine.onReceipt(receipt!, line).number}',
          line.productName,
        ),
      );
    } catch (e) {
      await mainLocalLog('Error undoing a settlement: $e');
      return refuse('The settlement could not be undone. Please try again.');
    } finally {
      _settling.remove(lineUuid);
    }
  }

  // Undoing a move to the customer's account takes the money off it
  // again, so it has to be there still.
  String? _creditSpentError(TempMainReceipt refund) {
    final credits = _creditsOf(refund.uuid ?? '');
    final credited = credits.fold<double>(0, (sum, c) => sum + (c.amount ?? 0));
    if ((refund.customerAccount ?? 0) >= 0) return null;
    if (credits.isEmpty) {
      return 'The customer\'s account entry isn\'t on this device. Connect to '
          'the internet and try again.';
    }
    final customer =
        returnCustomersSingle().customers
            .where((c) => c.uuid == refund.customerUuid)
            .firstOrNull;
    if (customer == null) {
      return 'The customer isn\'t on this device, so their account can\'t be '
          'changed.';
    }
    return customer.getBalance() + 0.01 < credited
        ? 'The customer has already used some of this money, so it can\'t be '
            'undone.'
        : null;
  }

  // Delete on a refund receipt's own page: undoes the settlement it
  // belongs to. When the service was booked again since, only the refund
  // is deleted, and the money counts as paid again.
  Future<ServiceStatusChange> deleteServiceRefund(
    TempMainReceipt refund,
  ) async {
    final source = ServiceRefundSource.of(refund);
    if (source == null || refund.uuid == null) {
      return const ServiceStatusChange.refused(
        'What this refund was for could not be found.',
      );
    }
    final lines =
        _invoiceHere(source.invoiceUuid)?.getItems() ??
        _receiptHere(source.receiptUuid)?.getItems();
    if (lines == null) {
      return ServiceStatusChange.refused(
        'Its ${source.documentLabel.toLowerCase()} isn\'t on this device. '
        'Connect to the internet and try again.',
      );
    }
    final line = lines.where((l) => l.uuid == source.lineUuid).firstOrNull;
    if (line?.settlement?.receiptUuid == refund.uuid) {
      return undoSettlement(
        receiptUuid: source.receiptUuid,
        invoiceUuid: source.invoiceUuid,
        lineUuid: source.lineUuid,
      );
    }
    if (!userCanUndoSettlement()) {
      return const ServiceStatusChange.refused(
        'You need the Delete Sales permission.',
      );
    }
    final error = _creditSpentError(refund);
    if (error != null) return ServiceStatusChange.refused(error);
    try {
      await _takeBackRefund(refund);
      return await _logServiceLineChange(
        returnEventsLogProvider().receiptAdapter(
          refund,
          [line?.productName ?? 'Service'],
          3,
          message: 'Service Refund Deleted #${source.number}',
        ),
      );
    } catch (e) {
      await mainLocalLog('Error deleting a service refund: $e');
      return const ServiceStatusChange.refused(
        'The refund could not be deleted. Please try again.',
      );
    }
  }

  // Why [receipt] can't be deleted, or null: money was given back for a
  // service on it, or it paid for a settlement. [newAmount]: why an
  // invoice's payment can't be lowered to it.
  String? settlementDeleteError(
    TempMainReceipt receipt, {
    double newAmount = 0,
  }) =>
      settledReceiptError(receipt) ??
      invoicePaymentDeleteError(
        payment: receipt,
        invoice: _invoiceHere(receipt.invoiceUuid),
        receipts: returnReceiptProviderSingle().receipts,
        newAmount: newAmount,
      );

  // Why an order can't be deleted, or null: money was given back for a
  // service on one of its deliveries.
  String? orderSettlementDeleteError(String? orderUuid) =>
      returnReceiptProviderSingle().receipts
          .where((r) => orderUuid != null && r.orderUuid == orderUuid)
          .map(settledReceiptError)
          .nonNulls
          .firstOrNull;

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
