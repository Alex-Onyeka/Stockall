import 'package:flutter/foundation.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_editor_controller.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_labels.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';

// What both editor layouts need.
class TemplateEditorArgs {
  final TemplateEditorController controller;
  final PosPaper paper;
  final bool canEdit;
  final String reference;
  final void Function(TemplateFormat format) onSwitchFormat;
  final Future<void> Function() onSave;
  final VoidCallback onBack;

  const TemplateEditorArgs({
    required this.controller,
    required this.paper,
    required this.canEdit,
    required this.reference,
    required this.onSwitchFormat,
    required this.onSave,
    required this.onBack,
  });

  String get title =>
      '${templateDocTypeLabel(controller.type)} Template';
}
