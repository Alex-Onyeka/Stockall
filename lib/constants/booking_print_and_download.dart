import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart'
    show ExportAlign;
import 'package:stockall/pages/report/components/export/report_roll_builder.dart'
    show
        RollDivider,
        RollGap,
        RollLine,
        RollPair,
        RollPaper,
        RollText,
        rollDocumentHeader,
        rollDocumentRemark;
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/pos_printing/pos_print_dispatcher.dart';
import 'package:stockall/services/printing/app_printer_service.dart';

String _shortBookingRef(BookingRecord booking) {
  final head = booking.uuid.split('-').first;
  return (head.length > 6 ? head.substring(0, 6) : head).toUpperCase();
}

String _bookingStatusText(BookingRecord booking, DateTime now) {
  switch (booking.status) {
    case BookingStatus.cancelled:
      return 'Cancelled';
    case BookingStatus.checkedOut:
      return 'Checked Out';
    case BookingStatus.noShow:
      return 'No-Show';
    case BookingStatus.reserved:
      return 'Reserved';
    default:
      if (now.isBefore(booking.start)) return 'Upcoming';
      if (now.isAfter(booking.end)) return 'Due for Check-Out';
      return 'Active';
  }
}

DocBadgeTone _bookingStatusTone(BookingRecord booking, DateTime now) {
  switch (booking.status) {
    case BookingStatus.cancelled:
    case BookingStatus.noShow:
      return DocBadgeTone.alert;
    case BookingStatus.checkedOut:
      return DocBadgeTone.good;
    case BookingStatus.reserved:
      return DocBadgeTone.good;
    default:
      if (now.isAfter(booking.end)) return DocBadgeTone.warning;
      return DocBadgeTone.good;
  }
}

String _bookingDurationText(BookingRecord booking) {
  if (booking.bookingType == BookingType.fullTime &&
      booking.billedHours >= 24 &&
      booking.billedHours % 24 == 0) {
    final days = booking.billedHours ~/ 24;
    return '$days ${days == 1 ? 'day' : 'days'} (${booking.billedHours} hrs)';
  }
  return '${booking.billedHours} ${booking.billedHours == 1 ? 'hour' : 'hours'}';
}

// The booking summary's A4 sections. The header and the closing remark
// are the Booking A4 template's ([template]), as on booking receipts:
// the remark once, at the end.
// An extra service's name for the documents: with its quantity and
// order ("Laundry, 2 Services, Service Invoice #ABCDE"), or marked as
// recorded before Services.
String _extraServiceName(BookingExtraServiceLine es) {
  final order = es.order;
  if (order == null) return '${es.name} (recorded before Services)';
  return '${es.name}, ${serviceQuantityLabel(es.quantity, es.unit)}, ${order.label} #${order.number}';
}

String _extraServiceStatus(BookingExtraServiceLine es) {
  final status = es.status;
  if (status == null) return '-';
  return serviceStatusDefinition(status, es.line?.serviceUuid).label;
}

List<({String name, double quantity, String unit, double amount})>
_bookingOrderItemLines(BookingOrderEntry o) {
  final lines = <({String name, double quantity, String unit, double amount})>[];
  if (o.receipt != null) {
    for (final item in o.receipt!.getItemsNoVoid()) {
      final qty = item.displayQuantity();
      lines.add((
        name: '${item.productName.trim()}${item.dimensionsLabel()}',
        quantity: qty,
        unit: item.unit?.trim().isNotEmpty == true ? item.unit!.trim() : '',
        amount: item.revenue,
      ));
    }
  } else if (o.invoice != null) {
    final live = (o.invoice!.getItemsNoVoid() ?? const []);
    for (final item in live) {
      final qty = item.displayQuantity();
      lines.add((
        name: '${item.productName.trim()}${item.dimensionsLabel()}',
        quantity: qty,
        unit: item.unit?.trim().isNotEmpty == true ? item.unit!.trim() : '',
        amount: item.revenue,
      ));
    }
  } else if (o.order != null) {
    for (final item in o.order!.orderItems) {
      lines.add((
        name: '${item.productName.trim()}${item.dimensionsLabel()}',
        quantity: item.quantity,
        unit: item.unit?.trim().isNotEmpty == true ? item.unit!.trim() : '',
        amount: item.revenue,
      ));
    }
  }
  return lines;
}

DocLayout bookingDetailsLayout({
  required BookingRecord booking,
  required BookingMoney money,
  required List<TempMainReceipt> payments,
  required List<BookingOrderEntry> orders,
  required List<BookingRoomService> services,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
}) {
  final fmt = docFormatFor(shop);
  final now = DateTime.now();
  final ref = _shortBookingRef(booking);
  final statusText = _bookingStatusText(booking, now);
  final statusTone = _bookingStatusTone(booking, now);
  // ORDERS lists New Order's records; service orders are under EXTRA
  // SERVICES, with the extra services recorded before Services.
  final itemOrders = bookingItemOrders(orders);
  final extraServices = bookingExtraServiceLines(booking, orders);

  final checkInAt = checkInTimeOf(booking);
  final checkOutAt =
      booking.checkedOutAt ??
      (booking.status == BookingStatus.checkedOut ? booking.end : null);

  final infoFields = <DocField>[
    DocField('Room', booking.roomName),
    DocField('Customer', bookingCustomerText(booking)),
    if (booking.customerPhone != null &&
        booking.customerPhone!.trim().isNotEmpty)
      DocField('Customer Phone', booking.customerPhone!.trim()),
    if (booking.customerIdNumber != null &&
        booking.customerIdNumber!.trim().isNotEmpty)
      DocField('Customer ID', booking.customerIdNumber!.trim()),
    if (booking.customerAdditionalInfo != null &&
        booking.customerAdditionalInfo!.trim().isNotEmpty)
      DocField('Additional Info', booking.customerAdditionalInfo!.trim()),
    DocField('Status', statusText),
    DocField('Booking Type', BookingType.label(booking.bookingType)),
    DocField('Created', formatDateWithTime(booking.createdAt)),
    DocField(
      'Check-In',
      checkInAt != null ? formatDateWithTime(checkInAt) : 'Nil',
    ),
    DocField(
      'Check-Out',
      checkOutAt != null ? formatDateWithTime(checkOutAt) : 'Nil',
    ),
    DocField('Billed Duration', _bookingDurationText(booking)),
    if (booking.rateName != null && booking.rateName!.isNotEmpty)
      DocField('Rate', booking.rateName!),
    if (booking.staffName != null && booking.staffName!.isNotEmpty)
      DocField('Staff', booking.staffName!),
    if (booking.status == BookingStatus.cancelled &&
        booking.cancelledAt != null)
      DocField('Cancelled At', formatDateWithTime(booking.cancelledAt!)),
  ];

  final totalRows = <DocTotalRow>[
    DocTotalRow('Room Subtotal', fmt.money(booking.subtotal)),
    if ((booking.discount ?? 0) > 0)
      DocTotalRow(
        BookingDiscountType.isFixed(booking.discountType)
            ? 'Discount'
            : 'Discount (${fmt.number(booking.discount!)}%)',
        '- ${fmt.money(booking.subtotal - booking.amount)}',
      ),
    DocTotalRow('Room Total', fmt.money(money.room)),
    if (money.overstay > 0)
      DocTotalRow(overstayChargeLabel(booking), fmt.money(money.overstay)),
    if (money.extraServicesTotal > 0)
      DocTotalRow(
        'Extra Services Total',
        fmt.money(money.extraServicesTotal),
      ),
    if (itemOrders.isNotEmpty)
      DocTotalRow('Orders Total', fmt.money(money.items)),
    DocTotalRow(
      'Grand Total',
      fmt.money(money.total),
      emphasize: true,
    ),
    DocTotalRow('Amount Paid', fmt.money(money.paid)),
    if (money.unpaidBalance > bookingMoneyTolerance)
      DocTotalRow(
        'Balance Due',
        fmt.money(money.unpaidBalance),
        emphasize: true,
      )
    else if (money.balance < -bookingMoneyTolerance)
      DocTotalRow(
        'Overpaid',
        fmt.money(-money.balance),
        emphasize: true,
      )
    else
      const DocTotalRow('Balance', 'Settled'),
  ];

  final paymentRows = <DocRow>[
    for (final p in payments)
      DocRow([
        formatDateWithTime(p.createdAt),
        p.salesTypeIndex == 5 ? 'Refund' : 'Payment',
        p.displayPayments().map((e) => e.method).join(', '),
        p.staffName ?? '-',
        '${p.salesTypeIndex == 5 ? '- ' : ''}${fmt.money(p.getTotalRevenue().abs())}',
      ]),
  ];

  final orderRows = <DocRow>[
    for (final o in itemOrders)
      DocRow([
        '#${o.number}',
        o.kind.label,
        '${o.itemCount}',
        fmt.money(o.total),
        fmt.money(o.settled),
      ]),
  ];

  final orderedItemRows = <DocRow>[
    for (final o in itemOrders)
      for (final item in _bookingOrderItemLines(o))
        DocRow([
          '#${o.number} (${o.kind.label})',
          item.name.isEmpty ? 'Item' : item.name,
          item.unit.isNotEmpty
              ? '${fmt.number(item.quantity)} ${item.unit}'
              : fmt.number(item.quantity),
          fmt.money(item.amount),
        ]),
  ];

  final extraServiceRows = <DocRow>[
    for (final es in extraServices)
      DocRow([
        formatDateWithTime(es.time),
        _extraServiceName(es),
        _extraServiceStatus(es),
        es.doneBy ?? 'No attendant',
        es.staffName ?? '-',
        fmt.money(es.total),
      ]),
  ];

  final regularServices =
      services.where((s) => !s.isExtra).toList();
  final serviceRows = <DocRow>[
    for (final s in regularServices)
      DocRow([
        formatDateWithTime(s.time),
        s.note ?? '-',
        s.subStaffName ?? 'No attendant',
        s.staffName ?? '-',
      ]),
  ];

  final notes = <String>[
    if (booking.comment != null && booking.comment!.trim().isNotEmpty)
      'Comment: ${booking.comment!.trim()}',
    if (booking.cancelReason != null && booking.cancelReason!.trim().isNotEmpty)
      'Cancel Reason: ${booking.cancelReason!.trim()}',
  ];

  final remark = template.closingRemark?.trim();

  return DocLayout(
    title: 'Booking #$ref',
    footer: DocFooter(left: 'Booking #$ref'),
    sections: [
      DocHeaderSection(templateDocShop(shop, assets, template)),
      DocTitleSection(
        'BOOKING DETAILS',
        subtitle: booking.roomName,
        note: 'Booking #$ref',
        badge: statusText.toUpperCase(),
        badgeTone: statusTone,
      ),
      DocInfoBoxSection('BOOKING INFORMATION', infoFields),
      const DocBandSection('SUMMARY & TOTALS'),
      DocTotalsSection(totalRows),
      const DocBandSection('PAYMENTS & REFUNDS', dark: false),
      DocTableSection(
        const [
          DocColumn('Date', flex: 3),
          DocColumn('Type', flex: 2),
          DocColumn('Method', flex: 2),
          DocColumn('Staff', flex: 2),
          DocColumn('Amount', flex: 2, align: DocAlign.right),
        ],
        paymentRows,
        emptyText: 'No payments or refunds recorded.',
      ),
      const DocBandSection('ORDERS (SALES, INVOICES & ORDERS)', dark: false),
      DocTableSection(
        const [
          DocColumn('Ref', flex: 2),
          DocColumn('Type', flex: 2),
          DocColumn('Items', flex: 1, align: DocAlign.center),
          DocColumn('Total', flex: 2, align: DocAlign.right),
          DocColumn('Settled', flex: 2, align: DocAlign.right),
        ],
        orderRows,
        emptyText: 'No orders recorded for this booking.',
      ),
      if (orderedItemRows.isNotEmpty) ...[
        const DocBandSection('ORDERED ITEMS BREAKDOWN', dark: false),
        DocTableSection(
          const [
            DocColumn('Order', flex: 2),
            DocColumn('Item', flex: 4),
            DocColumn('Qty', flex: 2, align: DocAlign.center),
            DocColumn('Amount', flex: 2, align: DocAlign.right),
          ],
          orderedItemRows,
          emptyText: 'No ordered items recorded.',
        ),
      ],
      const DocBandSection('EXTRA SERVICES', dark: false),
      DocTableSection(
        const [
          DocColumn('Time', flex: 3),
          DocColumn('Service', flex: 3),
          DocColumn('Status', flex: 2),
          DocColumn('Attendant', flex: 2),
          DocColumn('Staff', flex: 2),
          DocColumn('Amount', flex: 2, align: DocAlign.right),
        ],
        extraServiceRows,
        emptyText: 'No extra services recorded.',
      ),
      const DocBandSection('ROOM SERVICES', dark: false),
      DocTableSection(
        const [
          DocColumn('Time', flex: 3),
          DocColumn('Service Note', flex: 4),
          DocColumn('Attendant', flex: 2),
          DocColumn('Staff', flex: 2),
        ],
        serviceRows,
        emptyText: 'No room services recorded.',
      ),
      if (notes.isNotEmpty) DocTextSection(notes.join('\n')),
      if (remark != null && remark.isNotEmpty) DocRemarkSection(remark),
    ],
  );
}

Future<Uint8List> buildBookingDetailsA4Pdf({
  required BookingRecord booking,
  required BookingMoney money,
  required List<TempMainReceipt> payments,
  required List<BookingOrderEntry> orders,
  required List<BookingRoomService> services,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
  DocFonts? fonts,
}) async {
  final document = buildA4LayoutDocument(
    bookingDetailsLayout(
      booking: booking,
      money: money,
      payments: payments,
      orders: orders,
      services: services,
      shop: shop,
      assets: assets,
      template: template,
    ),
    fonts: fonts ?? await DocFonts.load(),
    theme: DocTheme.standard,
  );
  return document.save();
}

Future<Uint8List> buildBookingDetailsRollPdf({
  required BookingRecord booking,
  required BookingMoney money,
  required List<TempMainReceipt> payments,
  required List<BookingOrderEntry> orders,
  required List<BookingRoomService> services,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
  required int printerType,
  DocFonts? fonts,
}) async {
  final docFonts = fonts ?? await DocFonts.load();
  final fmt = docFormatFor(shop);
  // The Booking roll template's header and remark.
  final docShop = templateDocShop(shop, assets, template);
  final narrow = printerType == 1;
  final size = narrow ? 7.0 : 9.0;
  final now = DateTime.now();
  final ref = _shortBookingRef(booking);
  final statusText = _bookingStatusText(booking, now);
  final itemOrders = bookingItemOrders(orders);
  final extraServices = bookingExtraServiceLines(booking, orders);

  pw.Widget text(
    String value, {
    bool bold = false,
    double? fontSize,
    pw.TextAlign align = pw.TextAlign.left,
  }) => pw.Text(
    value,
    textAlign: align,
    style: pw.TextStyle(
      fontSize: fontSize ?? size,
      font: bold ? docFonts.bold : docFonts.regular,
    ),
  );

  pw.Widget infoRow(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(flex: 4, child: text(label, bold: true)),
        pw.SizedBox(width: 4),
        pw.Expanded(flex: 6, child: text(value, align: pw.TextAlign.right)),
      ],
    ),
  );

  pw.Widget row(String left, String right, {bool bold = false}) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: text(left, bold: bold)),
        pw.SizedBox(width: 6),
        pw.Flexible(
          flex: 0,
          child: text(right, bold: bold, align: pw.TextAlign.right),
        ),
      ],
    ),
  );

  pw.Widget divider() => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Divider(height: 1, thickness: 0.6, color: PdfColors.grey600),
  );

  final pdf = pw.Document(theme: docFonts.theme);
  pdf.addPage(
    pw.Page(
      pageTheme: docPageTheme(
        pageFormat: narrow ? PdfPageFormat.roll57 : PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.fromLTRB(5, 6, 5, 12),
        theme: docFonts.theme,
      ),
      build:
          (_) => pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              rollPdfHeader(
                docShop,
                regular: docFonts.regular,
                bold: docFonts.bold,
                narrow: narrow,
              ),
              divider(),
              text(
                'BOOKING DETAILS',
                bold: true,
                fontSize: size + 2,
                align: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 2),
              text(
                '${booking.roomName} · $statusText',
                bold: true,
                align: pw.TextAlign.center,
              ),
              divider(),
              infoRow('Booking #:', ref),
              infoRow('Customer:', bookingCustomerText(booking)),
              if (booking.customerPhone != null &&
                  booking.customerPhone!.trim().isNotEmpty)
                infoRow('Phone:', booking.customerPhone!.trim()),
              if (booking.customerIdNumber != null &&
                  booking.customerIdNumber!.trim().isNotEmpty)
                infoRow('Customer ID:', booking.customerIdNumber!.trim()),
              if (booking.customerAdditionalInfo != null &&
                  booking.customerAdditionalInfo!.trim().isNotEmpty)
                infoRow(
                  'Additional Info:',
                  booking.customerAdditionalInfo!.trim(),
                ),
              infoRow('Type:', BookingType.label(booking.bookingType)),
              infoRow('Created:', formatDateWithTime(booking.createdAt)),
              infoRow(
                'Check-In:',
                checkInTimeOf(booking) != null
                    ? formatDateWithTime(checkInTimeOf(booking)!)
                    : 'Nil',
              ),
              infoRow(
                'Check-Out:',
                (booking.checkedOutAt ??
                            (booking.status == BookingStatus.checkedOut
                                ? booking.end
                                : null)) !=
                        null
                    ? formatDateWithTime(
                      booking.checkedOutAt ?? booking.end,
                    )
                    : 'Nil',
              ),
              infoRow('Duration:', _bookingDurationText(booking)),
              if (booking.staffName != null && booking.staffName!.isNotEmpty)
                infoRow('Staff:', booking.staffName!),
              divider(),
              row('Room Total:', fmt.money(money.room)),
              if (money.overstay > 0)
                row(
                  '${overstayChargeLabel(booking)}:',
                  fmt.money(money.overstay),
                ),
              if (money.extraServicesTotal > 0)
                row('Extra Services:', fmt.money(money.extraServicesTotal)),
              if (itemOrders.isNotEmpty)
                row('Orders Total:', fmt.money(money.items)),
              row('Grand Total:', fmt.money(money.total), bold: true),
              row('Paid:', fmt.money(money.paid)),
              if (money.unpaidBalance > bookingMoneyTolerance)
                row('Balance Due:', fmt.money(money.unpaidBalance), bold: true)
              else if (money.balance < -bookingMoneyTolerance)
                row('Overpaid:', fmt.money(-money.balance), bold: true)
              else
                row('Balance:', 'Settled'),
              if (payments.isNotEmpty) ...[
                divider(),
                text('PAYMENTS & REFUNDS', bold: true),
                for (final p in payments) ...[
                  row(
                    '${p.salesTypeIndex == 5 ? 'Refund' : 'Payment'} (${p.displayPayments().map((e) => e.method).join(', ')})',
                    '${p.salesTypeIndex == 5 ? '-' : ''}${fmt.money(p.getTotalRevenue().abs())}',
                  ),
                  text(formatDateWithTime(p.createdAt)),
                ],
              ],
              if (itemOrders.isNotEmpty) ...[
                divider(),
                text('ORDERS', bold: true),
                for (final o in itemOrders) ...[
                  row(
                    '${o.kind.label} #${o.number} (${o.itemCount} ${o.itemCount == 1 ? 'item' : 'items'})',
                    fmt.money(o.total),
                    bold: true,
                  ),
                  for (final item in _bookingOrderItemLines(o))
                    row(
                      '  - ${item.name.isEmpty ? 'Item' : item.name} x${fmt.number(item.quantity)}',
                      fmt.money(item.amount),
                    ),
                ],
              ],
              if (extraServices.isNotEmpty) ...[
                divider(),
                text('EXTRA SERVICES', bold: true),
                for (final es in extraServices) ...[
                  row(_extraServiceName(es), fmt.money(es.total)),
                  text(
                    '${formatDateWithTime(es.time)} | ${es.doneBy ?? 'No attendant'}${es.status == null ? '' : ' | ${_extraServiceStatus(es)}'}',
                  ),
                ],
              ],
              if (services.isNotEmpty) ...[
                divider(),
                text('ROOM SERVICES', bold: true),
                for (final s in services) ...[
                  text(s.note ?? '-', bold: true),
                  text(
                    '${formatDateWithTime(s.time)} | ${s.subStaffName ?? 'No attendant'}',
                  ),
                ],
              ],
              if (booking.comment != null &&
                  booking.comment!.trim().isNotEmpty) ...[
                divider(),
                text('Note: ${booking.comment!.trim()}'),
              ],
              if (booking.cancelReason != null &&
                  booking.cancelReason!.trim().isNotEmpty) ...[
                divider(),
                text('Cancel Reason: ${booking.cancelReason!.trim()}'),
              ],
              divider(),
              text('Booking #$ref', align: pw.TextAlign.center),
              pw.SizedBox(height: 4),
              rollPdfRemark(
                template.closingRemark,
                docShop,
                bold: docFonts.bold,
                narrow: narrow,
              ),
            ],
          ),
    ),
  );
  return pdf.save();
}

// The booking summary for the roll printer (ESC/POS): the same content,
// in the same order, as buildBookingDetailsRollPdf, which web and "Use
// system print" print. A change to one goes in both.
List<RollLine> bookingDetailsRollLines({
  required BookingRecord booking,
  required BookingMoney money,
  required List<TempMainReceipt> payments,
  required List<BookingOrderEntry> orders,
  required List<BookingRoomService> services,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
  required RollPaper paper,
}) {
  final fmt = docFormatFor(shop);
  final docShop = templateDocShop(shop, assets, template);
  final ref = _shortBookingRef(booking);
  final statusText = _bookingStatusText(booking, DateTime.now());
  final itemOrders = bookingItemOrders(orders);
  final extraServices = bookingExtraServiceLines(booking, orders);
  final comment = booking.comment?.trim() ?? '';
  final cancelReason = booking.cancelReason?.trim() ?? '';

  return [
    ...rollDocumentHeader(docShop, paper),
    const RollDivider(),
    const RollText('BOOKING DETAILS', align: ExportAlign.center, bold: true),
    RollText(
      '${booking.roomName} - $statusText',
      align: ExportAlign.center,
      bold: true,
    ),
    const RollDivider(),
    RollPair('Booking #:', ref),
    RollPair('Customer:', bookingCustomerText(booking)),
    if (booking.customerPhone != null &&
        booking.customerPhone!.trim().isNotEmpty)
      RollPair('Phone:', booking.customerPhone!.trim()),
    if (booking.customerIdNumber != null &&
        booking.customerIdNumber!.trim().isNotEmpty)
      RollPair('Customer ID:', booking.customerIdNumber!.trim()),
    if (booking.customerAdditionalInfo != null &&
        booking.customerAdditionalInfo!.trim().isNotEmpty)
      RollPair('Additional Info:', booking.customerAdditionalInfo!.trim()),
    RollPair('Type:', BookingType.label(booking.bookingType)),
    RollPair('Created:', formatDateWithTime(booking.createdAt)),
    RollPair(
      'Check-In:',
      checkInTimeOf(booking) != null
          ? formatDateWithTime(checkInTimeOf(booking)!)
          : 'Nil',
    ),
    RollPair(
      'Check-Out:',
      (booking.checkedOutAt ??
                  (booking.status == BookingStatus.checkedOut
                      ? booking.end
                      : null)) !=
              null
          ? formatDateWithTime(booking.checkedOutAt ?? booking.end)
          : 'Nil',
    ),
    RollPair('Duration:', _bookingDurationText(booking)),
    if (booking.staffName != null && booking.staffName!.isNotEmpty)
      RollPair('Staff:', booking.staffName!),
    const RollDivider(),
    RollPair('Room Total:', fmt.money(money.room)),
    if (money.overstay > 0)
      RollPair('${overstayChargeLabel(booking)}:', fmt.money(money.overstay)),
    if (money.extraServicesTotal > 0)
      RollPair('Extra Services:', fmt.money(money.extraServicesTotal)),
    if (itemOrders.isNotEmpty)
      RollPair('Orders Total:', fmt.money(money.items)),
    RollPair('Grand Total:', fmt.money(money.total), bold: true),
    RollPair('Paid:', fmt.money(money.paid)),
    if (money.unpaidBalance > bookingMoneyTolerance)
      RollPair('Balance Due:', fmt.money(money.unpaidBalance), bold: true)
    else if (money.balance < -bookingMoneyTolerance)
      RollPair('Overpaid:', fmt.money(-money.balance), bold: true)
    else
      const RollPair('Balance:', 'Settled'),
    if (payments.isNotEmpty) ...[
      const RollDivider(),
      const RollText('PAYMENTS & REFUNDS', bold: true),
      for (final p in payments) ...[
        RollPair(
          '${p.salesTypeIndex == 5 ? 'Refund' : 'Payment'} (${p.displayPayments().map((e) => e.method).join(', ')})',
          '${p.salesTypeIndex == 5 ? '-' : ''}${fmt.money(p.getTotalRevenue().abs())}',
        ),
        RollText(formatDateWithTime(p.createdAt)),
      ],
    ],
    if (itemOrders.isNotEmpty) ...[
      const RollDivider(),
      const RollText('ORDERS', bold: true),
      for (final o in itemOrders) ...[
        RollPair(
          '${o.kind.label} #${o.number} (${o.itemCount} ${o.itemCount == 1 ? 'item' : 'items'})',
          fmt.money(o.total),
          bold: true,
        ),
        for (final item in _bookingOrderItemLines(o))
          RollPair(
            '- ${item.name.isEmpty ? 'Item' : item.name} x${fmt.number(item.quantity)}',
            fmt.money(item.amount),
          ),
      ],
    ],
    if (extraServices.isNotEmpty) ...[
      const RollDivider(),
      const RollText('EXTRA SERVICES', bold: true),
      for (final es in extraServices) ...[
        RollPair(_extraServiceName(es), fmt.money(es.total)),
        RollText(
          '${formatDateWithTime(es.time)} | ${es.doneBy ?? 'No attendant'}${es.status == null ? '' : ' | ${_extraServiceStatus(es)}'}',
        ),
      ],
    ],
    if (services.isNotEmpty) ...[
      const RollDivider(),
      const RollText('ROOM SERVICES', bold: true),
      for (final s in services) ...[
        RollText(s.note ?? '-', bold: true),
        RollText(
          '${formatDateWithTime(s.time)} | ${s.subStaffName ?? 'No attendant'}',
        ),
      ],
    ],
    if (comment.isNotEmpty) ...[
      const RollDivider(),
      RollText('Note: $comment'),
    ],
    if (cancelReason.isNotEmpty) ...[
      const RollDivider(),
      RollText('Cancel Reason: $cancelReason'),
    ],
    const RollDivider(),
    RollText('Booking #$ref', align: ExportAlign.center),
    const RollGap(),
    ...rollDocumentRemark(template.closingRemark, docShop),
  ];
}

/// Builds the booking details PDF bytes according to [settings] (A4 or
/// Receipt Roll 58mm/80mm) and the matching Booking [DocumentTemplate]
/// (A4 or Roll).
Future<Uint8List> buildBookingDetailsPdfForSettings({
  required BookingRecord booking,
  required BookingMoney money,
  required List<TempMainReceipt> payments,
  required List<BookingOrderEntry> orders,
  required List<BookingRoomService> services,
  required TempShopClass shop,
  required DocShopAssets assets,
  required AppPrinterSettings settings,
  DocumentTemplate? template,
  DocFonts? fonts,
}) {
  if (settings.documentType == AppPrintDocumentType.a4) {
    return buildBookingDetailsA4Pdf(
      booking: booking,
      money: money,
      payments: payments,
      orders: orders,
      services: services,
      shop: shop,
      assets: assets,
      template:
          template ??
          currentTemplate(TemplateDocType.booking, TemplateFormat.a4),
      fonts: fonts,
    );
  }
  return buildBookingDetailsRollPdf(
    booking: booking,
    money: money,
    payments: payments,
    orders: orders,
    services: services,
    shop: shop,
    assets: assets,
    template:
        template ??
        currentTemplate(TemplateDocType.booking, TemplateFormat.roll),
    printerType: settings.printerTypeInt,
    fonts: fonts,
  );
}

Future<void> downloadBookingDetailsPdf({
  required BuildContext context,
  required ThemeProvider theme,
  required BookingRecord booking,
  required BookingMoney money,
  required List<TempMainReceipt> payments,
  required List<BookingOrderEntry> orders,
  required List<BookingRoomService> services,
}) async {
  SalesAuthAction().downloadReceiptAction(
    context: context,
    action: () {
      showDialog(
        context: context,
        builder: (confirmDialog) {
          return ConfirmationAlert(
            theme: theme,
            title: 'Download Booking PDF',
            message:
                'You are about to download this booking summary as PDF. Are you sure you want to proceed?',
            action: () async {
              Navigator.of(confirmDialog).pop();
              try {
                final activeSettings = await AppPrinterService.loadSettings();
                final shop = returnShopProvider().userShop()!;
                final bytes = await buildBookingDetailsPdfForSettings(
                  booking: booking,
                  money: money,
                  payments: payments,
                  orders: orders,
                  services: services,
                  shop: shop,
                  assets: DocShopAssets.current(),
                  settings: activeSettings,
                );
                final now = DateTime.now();
                final ref = _shortBookingRef(booking);
                final fileName =
                    'downloaded_booking_${ref}_${now.millisecondsSinceEpoch}';
                if (kIsWeb) {
                  downloadPdfBytesWeb(bytes, '$fileName.pdf');
                  return;
                }
                if (Platform.isAndroid || Platform.isIOS) {
                  await Printing.sharePdf(
                    bytes: bytes,
                    filename: '$fileName.pdf',
                  );
                } else {
                  await FileSaver.instance.saveFile(
                    name: fileName,
                    fileExtension: 'pdf',
                    bytes: bytes,
                    mimeType: MimeType.pdf,
                  );
                }
              } catch (e, s) {
                await mainLocalLog('Error downloading booking PDF: $e\n$s');
              }
            },
          );
        },
      );
    },
  );
}

Future<void> printBookingDetails({
  required BuildContext context,
  required ThemeProvider theme,
  required BookingRecord booking,
  required BookingMoney money,
  required List<TempMainReceipt> payments,
  required List<BookingOrderEntry> orders,
  required List<BookingRoomService> services,
}) async {
  SalesAuthAction().printReceiptAction(
    context: context,
    action: () async {
      final safeContext = context;
      final printerSettings = await AppPrinterService.loadSettings();
      if (!safeContext.mounted) return;
      if (!kIsWeb &&
          !printerSettings.hasPrinter &&
          returnShopProvider().userShop()?.printType == null) {
        final saved = await showPrinterSettingsDialog(safeContext);
        if (saved == null || !safeContext.mounted) return;
      }
      if (!safeContext.mounted) return;
      showDialog(
        context: safeContext,
        builder: (confirmDialog) {
          return ConfirmationAlert(
            theme: theme,
            title: 'Print Booking',
            message:
                'You are about to print this booking summary. Are you sure you want to proceed?',
            action: () async {
              Navigator.of(confirmDialog).pop();
              try {
                final activeSettings = await AppPrinterService.loadSettings();
                final shop = returnShopProvider().userShop()!;
                final assets = DocShopAssets.current();
                final ref = _shortBookingRef(booking);
                if (activeSettings.documentType == AppPrintDocumentType.a4) {
                  final bytes = await buildBookingDetailsA4Pdf(
                    booking: booking,
                    money: money,
                    payments: payments,
                    orders: orders,
                    services: services,
                    shop: shop,
                    assets: assets,
                    template: currentTemplate(
                      TemplateDocType.booking,
                      TemplateFormat.a4,
                    ),
                  );
                  await AppPrinterService.printPdf(
                    onLayout: (_) async => bytes,
                    name: 'Booking_$ref',
                    format: PdfPageFormat.a4,
                  );
                } else {
                  final template = currentTemplate(
                    TemplateDocType.booking,
                    TemplateFormat.roll,
                  );
                  if (!safeContext.mounted) return;
                  // Straight to the POS printer (ESC/POS) on mobile and
                  // desktop; the system print dialog on web.
                  await printRollLines(
                    context: safeContext,
                    shopPrintType: activeSettings.printerTypeInt,
                    lines:
                        (paper) => bookingDetailsRollLines(
                          booking: booking,
                          money: money,
                          payments: payments,
                          orders: orders,
                          services: services,
                          shop: shop,
                          assets: assets,
                          template: template,
                          paper: paper,
                        ),
                    rollPdf:
                        (type) => buildBookingDetailsRollPdf(
                          booking: booking,
                          money: money,
                          payments: payments,
                          orders: orders,
                          services: services,
                          shop: shop,
                          assets: assets,
                          template: template,
                          printerType: type,
                        ),
                  );
                }
              } catch (e, s) {
                await mainLocalLog('Error printing booking: $e\n$s');
              }
            },
          );
        },
      );
    },
  );
}
