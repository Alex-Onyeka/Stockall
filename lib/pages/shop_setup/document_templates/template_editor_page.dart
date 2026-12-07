import 'package:flutter/material.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/add_product_one/add_product.dart'
    show checkPop;
import 'package:stockall/pages/shop_setup/document_templates/components/template_editor_args.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_editor_controller.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_labels.dart';
import 'package:stockall/pages/shop_setup/document_templates/platforms/template_editor_desktop.dart';
import 'package:stockall/pages/shop_setup/document_templates/platforms/template_editor_mobile.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/printing/app_printer_service.dart';

// Edits one document type's template, A4 or receipt roll, with a live
// preview. Holds the editor state; the mobile and desktop layouts only
// arrange it.
class TemplateEditorPage extends StatefulWidget {
  final TemplateDocType type;
  final TemplateFormat initialFormat;

  const TemplateEditorPage({
    super.key,
    required this.type,
    required this.initialFormat,
  });

  @override
  State<TemplateEditorPage> createState() => _TemplateEditorPageState();
}

class _TemplateEditorPageState extends State<TemplateEditorPage> {
  late final TemplateEditorController _controller;

  // The roll preview's width: the paper chosen in Printer Settings.
  PosPaper _paper = paperFromPrinterType(
    returnShopProvider().userShop()?.printType,
  );

  @override
  void initState() {
    super.initState();
    _controller = TemplateEditorController(
      type: widget.type,
      format: widget.initialFormat,
    );
    returnShopProvider().loadCachedLogo();
    AppPrinterService.loadSettings().then((settings) {
      if (mounted) setState(() => _paper = settings.paper);
    });
    // Refreshes the logo from Supabase when online (cache otherwise).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) returnShopProvider().getLogoImage(context);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // The same permission the old Receipt Template page asked to save.
  bool get _canEdit =>
      authorization(authorized: Authorizations().updateSale);

  void _switchFormat(TemplateFormat format) {
    if (format == _controller.format) return;
    if (!_controller.isDirty) {
      _controller.switchFormat(format);
      return;
    }
    showDialog(
      context: context,
      builder:
          (dialogCtx) => ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            title: 'Discard Changes',
            message:
                'Your changes to the ${templateFormatLabel(_controller.format)} template are not saved. Discard them and open the ${templateFormatLabel(format)} template?',
            actionButtonText: 'Discard',
            action: () {
              Navigator.of(dialogCtx).pop();
              _controller.switchFormat(format);
            },
          ),
    );
  }

  Future<void> _save() async {
    await _controller.save();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${templateDocTypeLabel(widget.type)} ${templateFormatLabel(_controller.format)} template saved',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return PopScope(
          canPop: !_controller.isDirty,
          onPopInvokedWithResult: (didPop, result) {
            checkPop(
              context: context,
              didPop: didPop,
              conditionX: _controller.isDirty,
            );
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final args = TemplateEditorArgs(
                controller: _controller,
                paper: _paper,
                canEdit: _canEdit,
                reference: shopRef(),
                onSwitchFormat: _switchFormat,
                onSave: _save,
                onBack: () => Navigator.of(context).maybePop(),
              );
              if (constraints.maxWidth < mobileScreen) {
                return TemplateEditorMobile(args: args);
              }
              return TemplateEditorDesktop(args: args);
            },
          ),
        );
      },
    );
  }
}
