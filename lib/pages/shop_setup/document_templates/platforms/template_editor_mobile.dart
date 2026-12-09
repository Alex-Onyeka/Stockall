import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_editor_args.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_format_toggle.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_preview.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_settings_panel.dart';

// The preview pinned on top (tap for full screen), the settings
// scrolling below, Save at the bottom.
class TemplateEditorMobile extends StatelessWidget {
  final TemplateEditorArgs args;

  const TemplateEditorMobile({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shopProvider = returnShopProvider(context: context);
    final shop = shopProvider.userShop();
    final controller = args.controller;

    if (shop == null) {
      return Scaffold(
        appBar: AppBar(title: Text(args.title)),
        body: const Center(child: Text('No shop selected')),
      );
    }

    TemplatePreview preview() => TemplatePreview(
      template: controller.draft,
      shop: shop,
      paper: args.paper,
      logo: shopProvider.selectedLogo,
      logoIsWide:
          (shopProvider.imageWidth ?? 0) > 2 * (shopProvider.imageHeight ?? 0),
      reference: args.reference,
    );

    void openFullScreen() {
      Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder:
              (_) => Scaffold(
                appBar: AppBar(title: const Text('Preview')),
                body: Container(color: Colors.grey.shade200, child: preview()),
              ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: args.onBack),
        centerTitle: true,
        title: Text(
          args.title,
          style: TextStyle(
            fontSize: theme.mobileTexts.h4.fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: TemplateFormatToggle(
                value: controller.format,
                onChanged: args.onSwitchFormat,
              ),
            ),
          ),
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.38,
            child: GestureDetector(
              onTap: openFullScreen,
              child: Container(
                color: Colors.grey.shade200,
                child: Stack(
                  children: [
                    Positioned.fill(child: preview()),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: IconButton.filledTonal(
                        tooltip: 'Full screen',
                        onPressed: openFullScreen,
                        icon: const Icon(Icons.open_in_full, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: TemplateSettingsPanel(
              controller: controller,
              shop: shop,
              theme: theme,
              canEdit: args.canEdit,
            ),
          ),
        ],
      ),
      bottomNavigationBar:
          args.canEdit
              ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Opacity(
                    opacity:
                        controller.isDirty && !controller.saving ? 1 : 0.5,
                    child: MainButtonP(
                      themeProvider: theme,
                      text:
                          controller.saving
                              ? 'Saving...'
                              : controller.isDirty
                              ? 'Save Template'
                              : 'Saved',
                      action: () {
                        if (controller.isDirty && !controller.saving) {
                          args.onSave();
                        }
                      },
                    ),
                  ),
                ),
              )
              : null,
    );
  }
}
