import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';

/// Represents a single item voided/deleted from a cart on a receipt or invoice.
class VoidedCartItemEntry {
  final TempProductSaleRecord line;
  final TempMainReceipt? receipt;
  final TempInvoice? invoice;
  final String itemName;
  final double quantity;
  final String unit;
  final double amount;
  final String staffName;
  final String? voidReason;
  final DateTime createdAt;
  final String refCode;

  const VoidedCartItemEntry({
    required this.line,
    this.receipt,
    this.invoice,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.amount,
    required this.staffName,
    this.voidReason,
    required this.createdAt,
    required this.refCode,
  });

  bool get isInvoice => invoice != null && receipt == null;
}

/// Extracts all voided/deleted cart items (`isVoid == true`) from [receipts]
/// and optional [invoices], sorted newest first.
List<VoidedCartItemEntry> extractVoidedCartItems(
  Iterable<TempMainReceipt> receipts, {
  Iterable<TempInvoice> invoices = const [],
}) {
  final out = <VoidedCartItemEntry>[];
  final seen = <String>{};

  for (final r in receipts) {
    final voidLines =
        (r.items ?? const <TempProductSaleRecord>[])
            .where((item) => item.isVoid == true)
            .toList();
    if (voidLines.isEmpty) continue;
    final ref =
        r.barcode?.trim().isNotEmpty == true
            ? '#${r.barcode!.trim()}'
            : (r.id != null ? '#${r.id}' : '#${(r.uuid ?? '').split('-').first.toUpperCase()}');
    for (final line in voidLines) {
      final key = 'r:${r.uuid}:${line.uuid}';
      if (!seen.add(key)) continue;
      final staff =
          line.voidedByName?.trim().isNotEmpty == true
              ? line.voidedByName!.trim()
              : (line.staffName?.trim().isNotEmpty == true
                  ? line.staffName!.trim()
                  : (r.checkoutStaffName?.trim().isNotEmpty == true
                      ? r.checkoutStaffName!.trim()
                      : (r.staffName?.trim().isNotEmpty == true
                          ? r.staffName!.trim()
                          : 'Staff')));
      final reason = line.voidReason?.trim();
      out.add(
        VoidedCartItemEntry(
          line: line,
          receipt: r,
          itemName:
              line.productName.trim().isNotEmpty
                  ? '${line.productName.trim()}${line.dimensionsLabel()}'
                  : 'Item',
          quantity: line.displayQuantity(),
          unit: line.unit?.trim() ?? '',
          amount: line.revenue,
          staffName: staff,
          voidReason: (reason != null && reason.isNotEmpty) ? reason : null,
          createdAt: (line.voidedAt ?? line.createdAt).toLocal(),
          refCode: ref,
        ),
      );
    }
  }

  for (final inv in invoices) {
    final voidLines =
        (inv.items ?? const <TempProductSaleRecord>[])
            .where((item) => item.isVoid == true)
            .toList();
    if (voidLines.isEmpty) continue;
    final ref =
        inv.barcode?.trim().isNotEmpty == true
            ? '#${inv.barcode!.trim()}'
            : (inv.id != null ? '#${inv.id}' : '#${(inv.uuid ?? '').split('-').first.toUpperCase()}');
    for (final line in voidLines) {
      final key = 'i:${inv.uuid}:${line.uuid}';
      if (!seen.add(key)) continue;
      final staff =
          line.voidedByName?.trim().isNotEmpty == true
              ? line.voidedByName!.trim()
              : (line.staffName?.trim().isNotEmpty == true
                  ? line.staffName!.trim()
                  : (inv.checkoutStaffName?.trim().isNotEmpty == true
                      ? inv.checkoutStaffName!.trim()
                      : (inv.staffName.trim().isNotEmpty
                          ? inv.staffName.trim()
                          : 'Staff')));
      final reason = line.voidReason?.trim();
      out.add(
        VoidedCartItemEntry(
          line: line,
          invoice: inv,
          itemName:
              line.productName.trim().isNotEmpty
                  ? '${line.productName.trim()}${line.dimensionsLabel()}'
                  : 'Item',
          quantity: line.displayQuantity(),
          unit: line.unit?.trim() ?? '',
          amount: line.revenue,
          staffName: staff,
          voidReason: (reason != null && reason.isNotEmpty) ? reason : null,
          createdAt: (line.voidedAt ?? line.createdAt).toLocal(),
          refCode: ref,
        ),
      );
    }
  }

  out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return out;
}

/// Reusable clickable tile for a single voided/deleted cart item.
class VoidedCartItemTile extends StatelessWidget {
  final VoidedCartItemEntry entry;

  const VoidedCartItemTile({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final fmt = NumberFormat('#,##0.##');
    final timeStr = DateFormat('MMM d, h:mm a').format(entry.createdAt);
    final qtyStr =
        entry.unit.isNotEmpty
            ? '${fmt.format(entry.quantity)} ${entry.unit}'
            : '${fmt.format(entry.quantity)} qty';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => ReceiptPage(
                    response: CheckoutResponse(
                      receipt: entry.receipt,
                      invoice: entry.invoice,
                    ),
                    isMain: false,
                  ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.red.shade50.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.red.shade100),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(
                  Icons.remove_shopping_cart_outlined,
                  size: 16,
                  color: Colors.red.shade700,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.itemName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: Colors.grey.shade900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          entry.refCode,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Deleted by: ${entry.staffName}  •  $qtyStr  •  $timeStr',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.red.shade100),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.comment_outlined,
                            size: 13,
                            color: Colors.red.shade600,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              entry.voidReason ?? 'No comment provided',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                fontStyle:
                                    entry.voidReason == null
                                        ? FontStyle.italic
                                        : FontStyle.normal,
                                color:
                                    entry.voidReason == null
                                        ? Colors.grey.shade500
                                        : Colors.grey.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoneyBig(amount: entry.amount, context: context),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: theme.mobileTexts.b3.fontSize,
                      color: Colors.red.shade700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Colors.grey.shade500,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Expandable card section for General Report displaying voided/deleted cart items.
class GeneralReportVoidedItemsSection extends StatefulWidget {
  final List<VoidedCartItemEntry> items;

  const GeneralReportVoidedItemsSection({super.key, required this.items});

  @override
  State<GeneralReportVoidedItemsSection> createState() =>
      _GeneralReportVoidedItemsSectionState();
}

class _GeneralReportVoidedItemsSectionState
    extends State<GeneralReportVoidedItemsSection> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final totalVoided = widget.items.fold<double>(
      0.0,
      (sum, e) => sum + e.amount,
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.remove_shopping_cart_outlined,
                      size: 18,
                      color: Colors.red.shade700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Voided / Deleted Cart Items',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: theme.mobileTexts.b3.fontSize,
                            color: Colors.grey.shade900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.items.length} ${widget.items.length == 1 ? 'item' : 'items'} deleted from cart',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.items.isNotEmpty) ...[
                    Text(
                      formatMoneyBig(amount: totalVoided, context: context),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: theme.mobileTexts.b3.fontSize,
                        color: Colors.red.shade700,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: Colors.grey.shade600,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(height: 1, color: Colors.grey.shade200),
            if (widget.items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'No voided or deleted cart items in this period.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  spacing: 8,
                  children:
                      widget.items
                          .map((entry) => VoidedCartItemTile(entry: entry))
                          .toList(),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
