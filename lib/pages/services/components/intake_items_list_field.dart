import 'package:flutter/material.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Continuous list of intake items for Drop-off services.
/// Starts with one text field; tapping the '+' button appends another field.
class IntakeItemsListField extends StatefulWidget {
  final ThemeProvider theme;
  final List<TextEditingController> controllers;
  final VoidCallback onChanged;
  final String title;
  final String hint;

  const IntakeItemsListField({
    super.key,
    required this.theme,
    required this.controllers,
    required this.onChanged,
    this.title = 'Item / Intake Details (Optional)',
    this.hint = 'e.g. 3 white shirts',
  });

  /// Encodes non-empty item rows into a newline-separated string for storage.
  static String? encode(
    List<TextEditingController> controllers,
  ) {
    final lines =
        controllers
            .map((c) => c.text.trim())
            .where((t) => t.isNotEmpty)
            .toList();
    return lines.isEmpty ? null : lines.join('\n');
  }

  /// Formats stored intake notes inline, separated by commas (for details & receipts).
  static String formatInline(String raw) {
    final parts =
        raw
            .split('\n')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
    return parts.join(', ');
  }

  /// Decodes a stored intake notes string back into controllers (always >= 1).
  static List<TextEditingController> decode(String? raw) {
    final lines =
        (raw ?? '')
            .split('\n')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
    if (lines.isEmpty) return [TextEditingController()];
    return [
      for (final line in lines)
        TextEditingController(text: line),
    ];
  }

  @override
  State<IntakeItemsListField> createState() =>
      _IntakeItemsListFieldState();
}

class _IntakeItemsListFieldState
    extends State<IntakeItemsListField> {
  final List<FocusNode> _focusNodes = [];

  @override
  void initState() {
    super.initState();
    _syncFocusNodes();
  }

  @override
  void didUpdateWidget(
    covariant IntakeItemsListField oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    _syncFocusNodes();
  }

  void _syncFocusNodes() {
    while (_focusNodes.length < widget.controllers.length) {
      _focusNodes.add(FocusNode());
    }
    while (_focusNodes.length > widget.controllers.length) {
      _focusNodes.removeLast().dispose();
    }
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _addRow() {
    setState(() {
      widget.controllers.add(TextEditingController());
      _syncFocusNodes();
    });
    widget.onChanged();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _focusNodes.isNotEmpty) {
        _focusNodes.last.requestFocus();
      }
    });
  }

  void _removeRow(int index) {
    if (widget.controllers.length <= 1) {
      widget.controllers.first.clear();
      widget.onChanged();
      return;
    }
    final removed = widget.controllers.removeAt(index);
    final node = _focusNodes.removeAt(index);
    setState(() {});
    widget.onChanged();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      removed.dispose();
      node.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final primary = theme.lightModeColor.prColor300;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          widget.title,
          style: TextStyle(
            fontSize: theme.mobileTexts.b3.fontSize - 1,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        for (var i = 0; i < widget.controllers.length; i++)
          Row(
            spacing: 6,
            children: [
              Expanded(
                child: TextField(
                  controller: widget.controllers[i],
                  focusNode: _focusNodes[i],
                  onChanged: (_) => widget.onChanged(),
                  textCapitalization:
                      TextCapitalization.sentences,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                  ),
                  decoration: InputDecoration(
                    hintText:
                        i == 0
                            ? widget.hint
                            : 'Item ${i + 1}',
                    hintStyle: TextStyle(
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade500,
                    ),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 11,
                        ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        5,
                      ),
                      borderSide: BorderSide(
                        color: Colors.grey.shade400,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        5,
                      ),
                      borderSide: BorderSide(
                        color: Colors.grey.shade400,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        5,
                      ),
                      borderSide: BorderSide(
                        color: primary,
                        width: 1.3,
                      ),
                    ),
                  ),
                ),
              ),
              if (i == widget.controllers.length - 1)
                InkWell(
                  key: const ValueKey(
                    'addIntakeItemButton',
                  ),
                  mouseCursor: SystemMouseCursors.click,
                  borderRadius: BorderRadius.circular(4),
                  onTap: _addRow,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: primary.withValues(
                        alpha: 0.12,
                      ),
                      borderRadius: BorderRadius.circular(
                        4,
                      ),
                      border: Border.all(
                        color: primary.withValues(
                          alpha: 0.35,
                        ),
                      ),
                    ),
                    child: Icon(
                      Icons.add,
                      size: 18,
                      color: primary,
                    ),
                  ),
                ),
              if (widget.controllers.length > 1)
                InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _removeRow(i),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      Icons.close,
                      size: 17,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
