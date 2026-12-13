import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/class/staff_report_table_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_logic.dart';

import '../staff_report_fixtures.dart';

// Shared by the Services by Staff tests.

const ada = 'real_user:staff-a';
const bayo = 'real_user:staff-b';
const chi = 'sub_staff:sub-c';

const names = {ada: 'Ada Obi', bayo: 'Bayo Ade', chi: 'Chi'};

DateTime oct(int day, [int hour = 12, int minute = 0]) =>
    DateTime(2026, 10, day, hour, minute);

/// A sold service done by [staff] (a key above), or no one.
TempProductSaleRecord done(
  String name, {
  String? staff = ada,
  String? savedName,
  double value = 1000,
  double quantity = 1,
  String unit = 'Session',
  DateTime? at,
  String? status = 'completed',
  bool isVoid = false,
}) {
  final id = staff?.split(':');
  return saleLine(revenue: value, quantity: quantity, isVoid: isVoid)
    ..productName = name
    ..serviceUuid = 'svc-${name.toLowerCase()}'
    ..unit = unit
    ..serviceStatus = status
    ..scheduledStart = at
    ..assignedStaffType = id?.first
    ..assignedStaffId = id?.last
    ..assignedStaffName = savedName ?? names[staff];
}

TempMainReceipt receipt(
  String uuid,
  List<TempProductSaleRecord> items, {
  DateTime? at,
  String staffId = 'staff-a',
  int type = 1,
  String? orderUuid,
  String? invoiceUuid,
  String? department,
  String? departmentName,
}) => testReceipt(
  uuid: uuid,
  createdAt: at ?? oct(17),
  staffId: staffId,
  salesTypeIndex: type,
  orderUuid: orderUuid,
  invoiceUuid: invoiceUuid,
  departmentUuid: department,
  items: items,
  cash: items.fold<double>(0, (sum, i) => sum + i.revenue),
)..departmentName = departmentName;

List<StaffServiceLine> linesOf({
  List<TempMainReceipt> receipts = const [],
  List<TempInvoice> invoices = const [],
  StaffReportAccess? access,
  Map<String, String> staffNames = names,
}) => StaffServices.lines(
  source: StaffServicesSource(
    receipts: receipts,
    invoices: invoices,
    staffNames: staffNames,
    shopId: 1,
  ),
  access: access ?? staffAccess(),
);

/// "Ada Obi: 2 for 3000.0", a row each.
List<String> summary(Iterable<StaffServicesRow> rows) => [
  for (final r in rows) '${r.name}: ${r.count} for ${r.value}',
];

const unassigned = unassignedStaffFilter;
