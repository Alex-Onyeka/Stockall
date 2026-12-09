import 'package:flutter/material.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_labels.dart';

// A4 / Receipt roll: which of the type's two templates is being edited.
class TemplateFormatToggle extends StatelessWidget {
  final TemplateFormat value;
  final ValueChanged<TemplateFormat> onChanged;

  const TemplateFormatToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<TemplateFormat>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: TemplateFormat.a4,
          label: Text(templateFormatLabel(TemplateFormat.a4)),
          icon: const Icon(Icons.description_outlined, size: 18),
        ),
        ButtonSegment(
          value: TemplateFormat.roll,
          label: Text(templateFormatLabel(TemplateFormat.roll)),
          icon: const Icon(Icons.receipt_outlined, size: 18),
        ),
      ],
      selected: {value},
      onSelectionChanged: (selection) => onChanged(selection.first),
    );
  }
}
