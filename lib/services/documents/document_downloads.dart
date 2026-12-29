import 'package:flutter/foundation.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_item_purchase_record/temp_item_purchase_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_purchase/temp_purchase.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/constants/constants_main.dart' show shopRef;
import 'package:stockall/constants/functions.dart'
    show savePdfDesktop, savePdfMobile;
import 'package:stockall/main.dart'
    show
        returnBookingRecordsProvider,
        returnDocumentTemplateProvider,
        returnShopProvider;
import 'package:stockall/services/documents/a4_document_pdf.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:universal_html/html.dart' as html;

// What the download and print buttons call: the right mapper for each
// document, the shop's details as the document's template shows them,
// and the A4 PDF. Only DocShopAssets.current() and currentTemplate()
// read app state; everything else takes its inputs.

// The shop's logo and reference, as the current prints read them.
class DocShopAssets {
  final Uint8List? logo;
  final bool logoIsWide;
  final String? reference;

  const DocShopAssets({this.logo, this.logoIsWide = false, this.reference});

  factory DocShopAssets.current() {
    final provider = returnShopProvider();
    provider.loadCachedLogo();
    return DocShopAssets(
      logo: provider.selectedLogo,
      logoIsWide:
          (provider.imageWidth ?? 0) > 2 * (provider.imageHeight ?? 0),
      reference: shopRef(),
    );
  }
}

// The shop's template for a kind of document in one format: the saved
// one, or the one its receipt settings give until it saves one.
DocumentTemplate currentTemplate(
  TemplateDocType type,
  TemplateFormat format,
) => returnDocumentTemplateProvider().templateFor(type, format);

// The template a receipt prints with: Booking for a booking payment or
// refund, Service for a service record payment or refund, Receipt for
// every other receipt.
TemplateDocType receiptTemplateType(TempMainReceipt receipt) =>
    receipt.isBookingReceipt
        ? TemplateDocType.booking
        : receipt.isServiceRecordReceipt
        ? TemplateDocType.service
        : TemplateDocType.receipt;

DocFormat docFormatFor(TempShopClass shop) =>
    DocFormat(currency: shop.currency);

// The header as [template] shows it.
DocShop templateDocShop(
  TempShopClass shop,
  DocShopAssets assets,
  DocumentTemplate template,
) => docShopFromTemplate(
  shop,
  template,
  logo: assets.logo,
  logoIsWide: assets.logoIsWide,
  reference: assets.reference,
);

SalesDocument receiptDownloadDocument({
  required TempMainReceipt receipt,
  required List<TempProductSaleRecord> records,
  required String staffName,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
  BookingRecord? booking,
}) => receiptDocument(
  receipt: receipt,
  records: records,
  staffName: staffName,
  shop: templateDocShop(shop, assets, template),
  fmt: docFormatFor(shop),
  footerText: template.closingRemark,
  booking:
      booking ??
      (receipt.bookingUuid != null
          ? returnBookingRecordsProvider().bookingByUuid(receipt.bookingUuid!)
          : null),
);

SalesDocument invoiceDownloadDocument({
  required TempInvoice invoice,
  required List<TempProductSaleRecord> records,
  required List<TempMainReceipt> receipts,
  required String staffName,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
}) => invoiceDocument(
  invoice: invoice,
  records: records,
  receipts: receipts,
  staffName: staffName,
  shop: templateDocShop(shop, assets, template),
  fmt: docFormatFor(shop),
  footerText: template.closingRemark,
);

SalesDocument orderDownloadDocument({
  required Orders order,
  required List<TempMainReceipt> receipts,
  required TempShopClass shop,
  required DocShopAssets assets,
  List<OrderItems>? items,
  required DocumentTemplate template,
}) => orderDocument(
  order: order,
  items: items,
  receipts: receipts,
  shop: templateDocShop(shop, assets, template),
  fmt: docFormatFor(shop),
  footerText: template.closingRemark,
);

SalesDocument purchaseDownloadDocument({
  required TempPurchase purchase,
  required List<TempItemPurchaseRecord> items,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
}) => purchaseDocument(
  purchase: purchase,
  items: items,
  shop: templateDocShop(shop, assets, template),
  fmt: docFormatFor(shop),
  footerText: template.closingRemark,
);

Future<Uint8List> salesDocumentA4Pdf(
  SalesDocument doc,
  TempShopClass shop, {
  DocFonts? fonts,
}) => buildA4DocumentPdf(doc, docFormatFor(shop), fonts: fonts);

// "downloaded_order_31112.1730000000000", without the extension, as the
// receipt, invoice and purchase downloads name theirs on mobile and
// desktop (the save and share helpers add ".pdf").
String documentDownloadName(DocType type, String? uuid, DateTime at) {
  final id = uuid ?? '';
  final short = id.length > 5 ? id.substring(0, 5) : id;
  return 'downloaded_${type.name}_$short.${at.millisecondsSinceEpoch}';
}

// "downloaded_order_1730000000000.pdf", as the other web downloads.
String documentWebDownloadName(DocType type, DateTime at) =>
    'downloaded_${type.name}_${at.millisecondsSinceEpoch}.pdf';

// The one path every record's Download takes: builds the A4 document
// and saves it on desktop, shares it on mobile or downloads it on web.
// Always A4: Printer Settings (A4 or receipt roll) are for Print only,
// so this must never read them, and [buildA4] uses the A4 template.
// [fileName] is given its ".pdf" when it has none.
Future<void> saveA4Download({
  required Future<Uint8List> Function() buildA4,
  required String fileName,
}) async {
  final bytes = await buildA4();
  final name =
      fileName.endsWith('.pdf')
          ? fileName.substring(0, fileName.length - 4)
          : fileName;
  if (kIsWeb) {
    downloadPdfBytesWeb(bytes, '$name.pdf');
  } else if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    await savePdfMobile(bytes, name);
  } else {
    await savePdfDesktop(bytes, name);
  }
}

// Downloads PDF bytes in the browser.
void downloadPdfBytesWeb(Uint8List bytes, String filename) {
  final blob = html.Blob([bytes], 'application/pdf');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor =
      html.AnchorElement(href: url)
        ..download = filename
        ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}
