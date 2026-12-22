import 'package:flutter/material.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_labels.dart';
import 'package:stockall/pages/shop_setup/document_templates/template_editor_page.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_template_rules.dart';

// General Settings → Edit Templates: every kind of document, each with
// its A4 and receipt roll template.
class EditTemplatesPage extends StatefulWidget {
  const EditTemplatesPage({super.key});

  @override
  State<EditTemplatesPage> createState() => _EditTemplatesPageState();
}

class _EditTemplatesPageState extends State<EditTemplatesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      returnDocumentTemplateProvider().getTemplates(shopId());
    });
  }

  void _open(TemplateDocType type, TemplateFormat format) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => TemplateEditorPage(type: type, initialFormat: format),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final templates = returnDocumentTemplateProvider(context: context);
    // Booking is listed only while Manage Hotel is on; Services only while
    // Manage Services is on.
    final shop = returnShopProvider(context: context).userShop();
    final manageHotel = shop?.manageHotel == true;
    final manageServices = shop?.manageServices == true;
    final isMobile = MediaQuery.of(context).size.width < mobileScreen;

    final body = Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Edit Templates',
          style: TextStyle(
            fontSize: theme.mobileTexts.h4.fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Printer Settings',
            onPressed: () => showPrinterSettingsDialog(context),
            icon: const Icon(Icons.print_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Choose how each document looks when you download or print it.',
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 14),
          for (final type in editableTemplateTypes(
            manageHotel: manageHotel,
            manageServices: manageServices,
          )) ...[
            _TemplateTypeCard(
              type: type,
              a4: templates.templateFor(type, TemplateFormat.a4),
              roll: templates.templateFor(type, TemplateFormat.roll),
              theme: theme,
              onOpen: (format) => _open(type, format),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );

    if (isMobile) return body;
    return DesktopCenterContainer(mainWidget: body);
  }
}

class _TemplateTypeCard extends StatelessWidget {
  final TemplateDocType type;
  final DocumentTemplate a4;
  final DocumentTemplate roll;
  final ThemeProvider theme;
  final void Function(TemplateFormat format) onOpen;

  const _TemplateTypeCard({
    required this.type,
    required this.a4,
    required this.roll,
    required this.theme,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                templateDocTypeIcon(type),
                color: theme.lightModeColor.prColor250,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      templateDocTypeLabel(type),
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      templateDocTypeDescription(type),
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _FormatButton(
                  format: TemplateFormat.a4,
                  template: a4,
                  theme: theme,
                  onTap: () => onOpen(TemplateFormat.a4),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FormatButton(
                  format: TemplateFormat.roll,
                  template: roll,
                  theme: theme,
                  onTap: () => onOpen(TemplateFormat.roll),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormatButton extends StatelessWidget {
  final TemplateFormat format;
  final DocumentTemplate template;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const _FormatButton({
    required this.format,
    required this.template,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.lightModeColor.prColor50,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            Icon(
              format == TemplateFormat.a4
                  ? Icons.description_outlined
                  : Icons.receipt_outlined,
              size: 18,
              color: theme.lightModeColor.prColor300,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    templateFormatLabel(format),
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b2.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    templateSummary(template),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.grey.shade500),
          ],
        ),
      ),
    );
  }
}
