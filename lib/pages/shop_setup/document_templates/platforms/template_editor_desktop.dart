import 'package:flutter/material.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_editor_args.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_format_toggle.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_preview.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_settings_panel.dart';

// Settings on the left, the live preview on the right, Save in the bar.
class TemplateEditorDesktop extends StatelessWidget {
  final TemplateEditorArgs args;

  const TemplateEditorDesktop({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shopProvider = returnShopProvider(context: context);
    final shop = shopProvider.userShop();
    final controller = args.controller;
    final saveEnabled =
        args.canEdit && controller.isDirty && !controller.saving;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: args.onBack),
        title: Text(
          args.title,
          style: TextStyle(
            fontSize: theme.mobileTexts.h4.fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TemplateFormatToggle(
            value: controller.format,
            onChanged: args.onSwitchFormat,
          ),
          const SizedBox(width: 16),
          if (args.canEdit)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: theme.lightModeColor.prColor250,
              ),
              onPressed: saveEnabled ? args.onSave : null,
              icon:
                  controller.saving
                      ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                      : const Icon(Icons.save_outlined, size: 18),
              label: Text(
                controller.isDirty ? 'Save Template' : 'Saved',
              ),
            ),
          const SizedBox(width: 16),
        ],
      ),
      body:
          shop == null
              ? const Center(child: Text('No shop selected'))
              : Row(
                children: [
                  SizedBox(
                    width: 400,
                    child: TemplateSettingsPanel(
                      controller: controller,
                      shop: shop,
                      theme: theme,
                      canEdit: args.canEdit,
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: Container(
                      color: Colors.grey.shade200,
                      child: TemplatePreview(
                        template: controller.draft,
                        shop: shop,
                        paper: args.paper,
                        logo: shopProvider.selectedLogo,
                        logoIsWide:
                            (shopProvider.imageWidth ?? 0) >
                            2 * (shopProvider.imageHeight ?? 0),
                        reference: args.reference,
                      ),
                    ),
                  ),
                ],
              ),
    );
  }
}
