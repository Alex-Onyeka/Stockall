import 'package:flutter/material.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart'
    show rollLogoBox;

// The receipt on screen after a sale follows its roll template: its
// header (logo, name, contact lines, shop ID, in the template's layout
// and logo size) and its closing remark. [type] is Receipt, or Booking
// for a booking payment or refund (receiptTemplateType).

// The shop's header as the roll template of [type] shows it.
DocShop _receiptRollShop(BuildContext context, TemplateDocType type) {
  final shop = returnShopProvider(context: context).userShop();
  final template = returnDocumentTemplateProvider(
    context: context,
  ).templateFor(type, TemplateFormat.roll);
  if (shop == null) return const DocShop(name: '');
  return templateDocShop(shop, DocShopAssets.current(), template);
}

bool _left(DocShop shop) => shop.layout == DocHeaderLayout.left;

class ReceiptTemplateHeader extends StatelessWidget {
  final ThemeProvider theme;
  final TemplateDocType type;

  const ReceiptTemplateHeader({
    super.key,
    required this.theme,
    this.type = TemplateDocType.receipt,
  });

  @override
  Widget build(BuildContext context) {
    final shop = _receiptRollShop(context, type);
    final left = _left(shop);
    final align = left ? TextAlign.left : TextAlign.center;
    // The roll's logo box in points, a little larger on screen.
    final box = rollLogoBox(shop);
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment:
            left ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          if (shop.logo != null) ...[
            SizedBox(
              height: box.height * 4 / 3,
              width: box.width * 2,
              child: Image.memory(
                shop.logo!,
                fit: BoxFit.contain,
                alignment: left ? Alignment.centerLeft : Alignment.center,
              ),
            ),
            const SizedBox(height: 5),
          ],
          if (shop.printsName)
            Text(
              shop.name,
              textAlign: align,
              style: TextStyle(
                fontSize: theme.mobileTexts.h4.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          for (final line in shop.contactLines) ...[
            const SizedBox(height: 4),
            Text(
              line,
              textAlign: align,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.grey.shade700,
              ),
            ),
          ],
          if (shop.reference != null) ...[
            const SizedBox(height: 4),
            Text(
              shop.reference!,
              textAlign: align,
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// The roll template's closing remark, in capitals as the roll prints
// it. Nothing when there is none.
class ReceiptTemplateRemark extends StatelessWidget {
  final ThemeProvider theme;
  final TemplateDocType type;

  const ReceiptTemplateRemark({
    super.key,
    required this.theme,
    this.type = TemplateDocType.receipt,
  });

  @override
  Widget build(BuildContext context) {
    final remark =
        returnDocumentTemplateProvider(context: context)
            .templateFor(type, TemplateFormat.roll)
            .closingRemark
            ?.trim();
    if (remark == null || remark.isEmpty) return const SizedBox.shrink();
    final left = _left(_receiptRollShop(context, type));
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: SizedBox(
        width: double.infinity,
        child: Text(
          remark.toUpperCase(),
          textAlign: left ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: theme.mobileTexts.b2.fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
