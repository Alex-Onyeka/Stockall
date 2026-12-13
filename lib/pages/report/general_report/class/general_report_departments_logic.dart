import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_expenses/temp_expenses_class.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_production_folder/temp_production_materials_usage/production_materials_usage.dart';
import 'package:stockall/classes/temp_production_folder/temp_productions/production_record.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/pages/report/purchase_report/purchase_report_table/class/purchase_report_table_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';

class GeneralReportDeptSummary {
  final String? departmentUuid;
  final String title;
  final int salesCount;
  final double salesTotal;
  final int invoicesCount;
  final double invoicesTotal;
  final int ordersCount;
  final int expensesCount;
  final double expensesTotal;
  final int purchasesCount;
  final double purchasesTotal;
  final int bookingsCount;
  final double bookingsTotal;
  final int productionsCount;
  final int materialUsagesCount;

  const GeneralReportDeptSummary({
    required this.departmentUuid,
    required this.title,
    this.salesCount = 0,
    this.salesTotal = 0,
    this.invoicesCount = 0,
    this.invoicesTotal = 0,
    this.ordersCount = 0,
    this.expensesCount = 0,
    this.expensesTotal = 0,
    this.purchasesCount = 0,
    this.purchasesTotal = 0,
    this.bookingsCount = 0,
    this.bookingsTotal = 0,
    this.productionsCount = 0,
    this.materialUsagesCount = 0,
  });
}

class GeneralReportDepartmentsBuilder {
  static String _normDept(String? uuid) =>
      (uuid == null || uuid.trim().isEmpty) ? '__NONE__' : uuid.trim();

  static bool _matches({
    required String scopeKey,
    required String? recordDeptUuid,
    required String? recordSessionUuid,
    required DateTime? recordCreatedAt,
    required ReceiptsReportPeriod period,
    required TimeOfDay? closingTime,
    required List<BusinessSession>? closedSessions,
    required bool perDepartmentSessions,
  }) {
    // Closed sessions: a record counts under the scope of the session it
    // belongs to. A shop-wide session takes every department's records.
    if (closedSessions != null && closedSessions.isNotEmpty) {
      return closedSessions.any(
        (s) =>
            _normDept(s.departmentUuid) == scopeKey &&
            sessionScopeMatchesRecord(
              session: s,
              recordSessionUuid: recordSessionUuid,
              recordCreatedAt: recordCreatedAt?.toLocal(),
              recordDepartmentUuid: recordDeptUuid,
              perDepartmentSessions: perDepartmentSessions,
            ),
      );
    }
    if (_normDept(recordDeptUuid) != scopeKey) return false;
    if (recordCreatedAt == null) return false;
    return period.contains(recordCreatedAt, closingTime: closingTime);
  }

  static List<GeneralReportDeptSummary> build({
    required bool manageDepartments,
    required bool canViewAllDepartments,
    required DepartmentClass? currentDepartment,
    required List<DepartmentClass> departments,
    required ReceiptsReportPeriod period,
    required TimeOfDay? closingTime,
    required List<BusinessSession>? closedSessions,
    // Shop-wide sessions (false): a closed session takes every
    // department's records.
    required bool perDepartmentSessions,
    required List<TempMainReceipt> receipts,
    required List<TempInvoice> invoices,
    required List<Orders> orders,
    required List<TempExpensesClass> expenses,
    required List<PurchaseReportRow> purchaseRows,
    required List<BookingRecord> bookings,
    required List<ProductionRecord> productions,
    required List<ProductionMaterialsUsage> materialUsages,
    required bool showInvoices,
    required bool showOrders,
    required bool showHotel,
    required bool showProduction,
  }) {
    final List<({String? uuid, String key, String label})> scopes = [];
    if (closedSessions != null && closedSessions.isNotEmpty) {
      final seen = <String>{};
      for (final s in closedSessions) {
        final key = _normDept(s.departmentUuid);
        if (seen.add(key)) {
          scopes.add((
            uuid: s.departmentUuid,
            key: key,
            label: sessionScopeDisplayName(
              departmentUuid: s.departmentUuid,
              departmentName: s.departmentName,
              manageDepartments: manageDepartments,
            ),
          ));
        }
      }
    } else if (manageDepartments && departments.isNotEmpty) {
      if (canViewAllDepartments && currentDepartment == null) {
        for (final d in departments) {
          scopes.add((uuid: d.uuid, key: _normDept(d.uuid), label: d.name));
        }
        scopes.add((uuid: null, key: '__NONE__', label: 'No Department'));
      } else if (currentDepartment != null) {
        scopes.add((
          uuid: currentDepartment.uuid,
          key: _normDept(currentDepartment.uuid),
          label: currentDepartment.name,
        ));
      } else {
        scopes.add((uuid: null, key: '__NONE__', label: 'No Department'));
      }
    } else {
      scopes.add((uuid: null, key: '__NONE__', label: 'Main Shop'));
    }

    return scopes.map((sc) {
      int salesCount = 0;
      double salesTotal = 0;
      for (final r in receipts) {
        final deptId = r.departmentUuidNew ?? r.departmentUuid?.toString();
        if (_matches(
          scopeKey: sc.key,
          recordDeptUuid: deptId,
          recordSessionUuid: r.sessionUuid,
          recordCreatedAt: r.createdAt,
          period: period,
          closingTime: closingTime,
          closedSessions: closedSessions,
          perDepartmentSessions: perDepartmentSessions,
        )) {
          if (!r.isBookingRefund) {
            salesCount++;
          }
          salesTotal += r.getTotalRevenue();
        }
      }

      int invoicesCount = 0;
      double invoicesTotal = 0;
      if (showInvoices) {
        for (final inv in invoices) {
          final deptId =
              inv.departmentUuidNew ?? inv.departmentUuid?.toString();
          if (_matches(
            scopeKey: sc.key,
            recordDeptUuid: deptId,
            recordSessionUuid: inv.sessionUuid,
            recordCreatedAt: inv.createdAt,
            period: period,
            closingTime: closingTime,
            closedSessions: closedSessions,
            perDepartmentSessions: perDepartmentSessions,
          )) {
            invoicesCount++;
            invoicesTotal += inv.getTotalMainRevenueInvoice();
          }
        }
      }

      int ordersCount = 0;
      if (showOrders) {
        for (final o in orders) {
          if (_matches(
            scopeKey: sc.key,
            recordDeptUuid: o.departmentUuid,
            recordSessionUuid: o.sessionUuid,
            recordCreatedAt: o.createdAt,
            period: period,
            closingTime: closingTime,
            closedSessions: closedSessions,
            perDepartmentSessions: perDepartmentSessions,
          )) {
            ordersCount++;
          }
        }
      }

      int expensesCount = 0;
      double expensesTotal = 0;
      for (final e in expenses) {
        if (e.isStockPurchase) continue;
        if (_matches(
          scopeKey: sc.key,
          recordDeptUuid: e.departmentUuid,
          recordSessionUuid: e.sessionUuid,
          recordCreatedAt: e.createdDate,
          period: period,
          closingTime: closingTime,
          closedSessions: closedSessions,
          perDepartmentSessions: perDepartmentSessions,
        )) {
          expensesCount++;
          expensesTotal += e.amount;
        }
      }

      int purchasesCount = 0;
      double purchasesTotal = 0;
      for (final p in purchaseRows) {
        if (_matches(
          scopeKey: sc.key,
          recordDeptUuid: p.purchase.departmentUuid,
          recordSessionUuid: p.purchase.sessionUuid,
          recordCreatedAt: p.purchase.createdAt,
          period: period,
          closingTime: closingTime,
          closedSessions: closedSessions,
          perDepartmentSessions: perDepartmentSessions,
        )) {
          purchasesCount++;
          purchasesTotal += p.total;
        }
      }

      int bookingsCount = 0;
      double bookingsTotal = 0;
      if (showHotel) {
        // Cancelled and no-show bookings count what they kept (as the
        // session report).
        for (final b in bookings) {
          if (_matches(
            scopeKey: sc.key,
            recordDeptUuid: b.departmentUuid,
            recordSessionUuid: b.sessionUuid,
            recordCreatedAt: b.createdAt,
            period: period,
            closingTime: closingTime,
            closedSessions: closedSessions,
            perDepartmentSessions: perDepartmentSessions,
          )) {
            bookingsCount++;
            bookingsTotal += bookingSessionAmount(b);
          }
        }
      }

      int productionsCount = 0;
      int materialUsagesCount = 0;
      if (showProduction) {
        for (final pr in productions) {
          if (_matches(
            scopeKey: sc.key,
            recordDeptUuid: pr.departmentId,
            recordSessionUuid: pr.sessionUuid,
            recordCreatedAt: pr.createdAt,
            period: period,
            closingTime: closingTime,
            closedSessions: closedSessions,
            perDepartmentSessions: perDepartmentSessions,
          )) {
            productionsCount++;
          }
        }
        for (final mu in materialUsages) {
          if (_matches(
            scopeKey: sc.key,
            recordDeptUuid: mu.departmentUuid,
            recordSessionUuid: mu.sessionUuid,
            recordCreatedAt: mu.createdAt,
            period: period,
            closingTime: closingTime,
            closedSessions: closedSessions,
            perDepartmentSessions: perDepartmentSessions,
          )) {
            materialUsagesCount++;
          }
        }
      }

      return GeneralReportDeptSummary(
        departmentUuid: sc.uuid,
        title: sc.label,
        salesCount: salesCount,
        salesTotal: salesTotal,
        invoicesCount: invoicesCount,
        invoicesTotal: invoicesTotal,
        ordersCount: ordersCount,
        expensesCount: expensesCount,
        expensesTotal: expensesTotal,
        purchasesCount: purchasesCount,
        purchasesTotal: purchasesTotal,
        bookingsCount: bookingsCount,
        bookingsTotal: bookingsTotal,
        productionsCount: productionsCount,
        materialUsagesCount: materialUsagesCount,
      );
    }).toList();
  }
}
