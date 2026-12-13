import 'package:stockall/classes/services/service_quantity_label.dart';
import 'package:stockall/services/documents/document_line_groups.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';

// The Sales page docket on an A4 page, as plain sections: the waiter's
// order before checkout. A bill (with totals) carries the Dockets
// template's header and closing remark; a kitchen ticket (no totals)
// keeps only the department and ticket details and the items.

class DocketInfo {
  final String department;
  final String staff;
  final String waiter;
  final String table;
  final String ticketNo;
  final DateTime date;

  const DocketInfo({
    required this.department,
    required this.staff,
    required this.waiter,
    required this.table,
    required this.ticketNo,
    required this.date,
  });
}

class DocketLine {
  final String name;
  final double quantity;
  final double amount;

  // A service, listed apart from items with its quantity and unit
  // ("2.5 Hours").
  final bool isService;
  final String? unit;

  // A service's time and staff, printed under the name.
  final List<String> notes;

  const DocketLine({
    required this.name,
    required this.quantity,
    required this.amount,
    this.isService = false,
    this.unit,
    this.notes = const [],
  });

  // "2" for an item, as before; "2.5 Hours" for a service.
  String quantityText(DocFormat fmt) =>
      isService ? serviceQuantityLabel(quantity, unit) : fmt.number(quantity);
}

const String docketDocumentTitle = 'DOCKET';

// withTotals: a bill (amounts, totals, header and remark); otherwise a
// kitchen ticket.
DocLayout docketA4Layout({
  required bool withTotals,
  required DocShop shop,
  required DocketInfo info,
  required List<DocketLine> lines,
  required DocFormat fmt,
  List<DocTotalRow> totals = const [],
  String? remark,
}) {
  final text = remark?.trim();
  final fields = <DocField>[
    if (info.department.trim().isNotEmpty)
      DocField('Department', info.department.trim()),
    if (withTotals && info.staff.trim().isNotEmpty)
      DocField('Staff', info.staff.trim()),
    if (info.waiter.trim().isNotEmpty) DocField('Waiter', info.waiter.trim()),
    if (withTotals && info.table.trim().isNotEmpty)
      DocField('Table', info.table.trim()),
    DocField('Ticket No.', info.ticketNo),
    DocField('Date', fmt.dateTime(info.date)),
  ];
  final columns = <DocColumn>[
    const DocColumn('#', flex: 1, align: DocAlign.center),
    const DocColumn('Item', flex: 11),
    const DocColumn('Qty', flex: 3, align: DocAlign.right),
    if (withTotals) const DocColumn('Amount', flex: 4, align: DocAlign.right),
  ];
  // Numbering runs on from Items into Services.
  var number = 0;
  return DocLayout(
    title: docketDocumentTitle,
    sections: [
      if (withTotals) DocHeaderSection(shop),
      DocTitleSection(docketDocumentTitle, subtitle: 'Ticket No. ${info.ticketNo}'),
      DocInfoBoxSection('General Information', fields),
      // Items, then Services, each with its band, when there are both.
      for (final group in docLineGroups(lines, (l) => l.isService)) ...[
        DocBandSection(group.heading ?? 'Items'),
        DocTableSection(
          columns,
          [
            for (final line in group.lines)
              DocRow([
                '${++number}',
                line.name,
                line.quantityText(fmt),
                if (withTotals) fmt.money(line.amount),
              ], notes: line.notes),
          ],
          emptyText: 'No items',
        ),
      ],
      if (withTotals && totals.isNotEmpty) DocTotalsSection(totals),
      if (withTotals && text != null && text.isNotEmpty)
        DocRemarkSection(text),
    ],
    footer: DocFooter(left: 'Docket ${info.ticketNo}'),
  );
}
