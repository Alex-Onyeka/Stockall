import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_editor_controller.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/template_labels.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_template_rules.dart';

// The template's settings, in the order they appear on the document:
// layout, logo, logo and name, logo size, contact details, closing
// remark. Shared by the mobile and desktop editors.
class TemplateSettingsPanel extends StatelessWidget {
  final TemplateEditorController controller;
  final TempShopClass shop;
  final ThemeProvider theme;

  // False hides the save-straight-away logo buttons (no permission).
  final bool canEdit;
  final EdgeInsets padding;

  const TemplateSettingsPanel({
    super.key,
    required this.controller,
    required this.shop,
    required this.theme,
    required this.canEdit,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 24),
  });

  @override
  Widget build(BuildContext context) {
    final t = controller.draft;
    final logo = returnShopProvider(context: context).selectedLogo;
    return ListView(
      padding: padding,
      children: [
        _Section(
          title: 'Layout',
          theme: theme,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final layout in layoutsFor(controller.format))
                _LayoutOption(
                  layout: layout,
                  roll: controller.format == TemplateFormat.roll,
                  selected: t.templateLayout == layout,
                  theme: theme,
                  onTap:
                      () => controller.update(
                        (d) => d.copyWith(layout: layout.name),
                      ),
                ),
            ],
          ),
        ),
        _Section(
          title: 'Business logo',
          subtitle: 'One logo for all documents. Changes save straight away.',
          theme: theme,
          child: _LogoCard(logo: logo, canEdit: canEdit, theme: theme),
        ),
        _Section(
          title: 'Show on the document',
          theme: theme,
          child: Column(
            children: [
              _ToggleRow(
                title: 'Business logo',
                subtitle:
                    t.showLogo && logo == null
                        ? 'No logo uploaded yet: the name prints instead'
                        : null,
                value: t.showLogo,
                theme: theme,
                onChanged:
                    () => controller.update(
                      (d) => d.copyWith(showLogo: !d.showLogo),
                    ),
              ),
              _ToggleRow(
                title: 'Business name',
                subtitle: t.showLogo ? null : 'Always shown when the logo is off',
                value: t.showName,
                enabled: t.showLogo,
                theme: theme,
                onChanged:
                    () => controller.update(
                      (d) => d.copyWith(showName: !d.showName),
                    ),
              ),
            ],
          ),
        ),
        _Section(
          title: 'Logo size',
          theme: theme,
          child: Wrap(
            spacing: 8,
            children: [
              for (final size in TemplateLogoSize.values)
                ChoiceChip(
                  label: Text(templateLogoSizeLabel(size)),
                  selected: t.templateLogoSize == size,
                  onSelected:
                      t.showLogo
                          ? (_) => controller.update(
                            (d) => d.copyWith(logoSize: size.name),
                          )
                          : null,
                ),
            ],
          ),
        ),
        _Section(
          title: 'Contact details',
          theme: theme,
          child: Column(
            children: [
              _contactRow(
                title: 'Address',
                value: shop.shopAddress,
                on: t.showAddress,
                toggle: (d) => d.copyWith(showAddress: !d.showAddress),
              ),
              _contactRow(
                title: 'Phone number',
                value: shop.phoneNumber,
                on: t.showPhone,
                toggle: (d) => d.copyWith(showPhone: !d.showPhone),
              ),
              _contactRow(
                title: 'Email',
                value: shop.email,
                on: t.showEmail,
                toggle: (d) => d.copyWith(showEmail: !d.showEmail),
              ),
              _contactRow(
                title: 'Facebook',
                value: shop.faceBookHandle,
                on: t.showFacebook,
                toggle: (d) => d.copyWith(showFacebook: !d.showFacebook),
              ),
              _contactRow(
                title: 'Instagram',
                value: shop.instaHandle,
                on: t.showInstagram,
                toggle: (d) => d.copyWith(showInstagram: !d.showInstagram),
              ),
            ],
          ),
        ),
        _Section(
          title: 'Closing remark',
          subtitle: 'Printed once at the end of the document.',
          theme: theme,
          child: _RemarkField(controller: controller, theme: theme),
        ),
      ],
    );
  }

  Widget _contactRow({
    required String title,
    required String? value,
    required bool on,
    required DocumentTemplate Function(DocumentTemplate) toggle,
  }) {
    final text = value?.trim() ?? '';
    final isSet = text.isNotEmpty;
    return _ToggleRow(
      title: title,
      subtitle: isSet ? text : 'Not set — add it in Shop details',
      value: isSet && on,
      enabled: isSet,
      theme: theme,
      onChanged: () => controller.update(toggle),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final ThemeProvider theme;

  const _Section({
    required this.title,
    required this.child,
    required this.theme,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: theme.mobileTexts.b1.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final bool enabled;
  final ThemeProvider theme;
  final VoidCallback onChanged;

  const _ToggleRow({
    required this.title,
    required this.value,
    required this.theme,
    required this.onChanged,
    this.subtitle,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b2.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            IgnorePointer(
              ignoring: !enabled,
              child: MyToggleButton(
                isSmall: true,
                boolValue: value,
                theme: theme,
                toggle: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LayoutOption extends StatelessWidget {
  final TemplateLayout layout;
  final bool roll;
  final bool selected;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const _LayoutOption({
    required this.layout,
    required this.roll,
    required this.selected,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = theme.lightModeColor.prColor250;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 112,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? theme.lightModeColor.prColor50 : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? accent : Colors.grey.shade300,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: SizedBox(
                height: 54,
                width: roll ? 44 : 76,
                child: _LayoutThumbnail(layout: layout, accent: accent),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              templateLayoutLabel(layout),
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              templateLayoutHint(layout),
              maxLines: 2,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize - 2,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// A sketch of the header: a square for the logo, bars for text.
class _LayoutThumbnail extends StatelessWidget {
  final TemplateLayout layout;
  final Color accent;

  const _LayoutThumbnail({required this.layout, required this.accent});

  Widget _bar(double width, {double height = 3, Color? color}) => Container(
    width: width,
    height: height,
    margin: const EdgeInsets.symmetric(vertical: 1.5),
    decoration: BoxDecoration(
      color: color ?? Colors.grey.shade400,
      borderRadius: BorderRadius.circular(2),
    ),
  );

  Widget _logo(double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: accent.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(2),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final Widget header;
    switch (layout) {
      case TemplateLayout.standard:
        header = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_logo(14), _bar(20, color: Colors.grey.shade600)],
            ),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [_bar(24), _bar(18), _bar(22)],
            ),
          ],
        );
      case TemplateLayout.centred:
        header = Column(
          children: [
            _logo(12),
            _bar(24, color: Colors.grey.shade600),
            _bar(30),
            _bar(22),
          ],
        );
      case TemplateLayout.compact:
        header = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _logo(12),
                const SizedBox(width: 4),
                _bar(26, height: 4, color: Colors.grey.shade600),
              ],
            ),
            const SizedBox(height: 3),
            _bar(60),
          ],
        );
      case TemplateLayout.left:
        header = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _logo(12),
            _bar(24, color: Colors.grey.shade600),
            _bar(28),
            _bar(20),
          ],
        );
    }
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          header,
          const SizedBox(height: 3),
          Container(height: 0.8, color: Colors.grey.shade400),
        ],
      ),
    );
  }
}

// The shop's logo with Upload/Replace and Remove. Both save at once, for
// every document.
class _LogoCard extends StatefulWidget {
  final Uint8List? logo;
  final bool canEdit;
  final ThemeProvider theme;

  const _LogoCard({
    required this.logo,
    required this.canEdit,
    required this.theme,
  });

  @override
  State<_LogoCard> createState() => _LogoCardState();
}

class _LogoCardState extends State<_LogoCard> {
  bool _busy = false;

  Future<void> _upload() async {
    setState(() => _busy = true);
    final res = await returnShopProvider().pickAndSaveLogo(context);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res == 'success' || res == 'cancelled') return;
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: widget.theme,
            title: 'Logo Not Saved',
            message: res,
          ),
    );
  }

  void _remove() {
    showDialog(
      context: context,
      builder:
          (dialogCtx) => ConfirmationAlert(
            theme: widget.theme,
            title: 'Remove Logo?',
            message:
                'The logo will be removed from all documents. You can upload a new one at any time.',
            action: () async {
              Navigator.of(dialogCtx).pop();
              setState(() => _busy = true);
              final res = await returnShopProvider().removeLogo();
              if (!mounted) return;
              setState(() => _busy = false);
              if (res == 'success') return;
              showDialog(
                context: context,
                builder:
                    (_) => InfoAlert(
                      theme: widget.theme,
                      title: 'Logo Not Removed',
                      message: res,
                    ),
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final logo = widget.logo;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Container(
            width: 84,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(6),
            ),
            child:
                _busy
                    ? const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                    : logo == null
                    ? Icon(Icons.image_outlined, color: Colors.grey.shade500)
                    : Padding(
                      padding: const EdgeInsets.all(6),
                      child: Image.memory(logo, fit: BoxFit.contain),
                    ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (widget.canEdit)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _upload,
                    icon: const Icon(Icons.upload_outlined, size: 18),
                    label: Text(logo == null ? 'Upload logo' : 'Replace'),
                  ),
                if (widget.canEdit && logo != null)
                  TextButton.icon(
                    onPressed: _busy ? null : _remove,
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: Colors.redAccent,
                    ),
                    label: const Text(
                      'Remove',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ),
                if (!widget.canEdit)
                  Text(
                    logo == null ? 'No logo uploaded' : 'Shop logo',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RemarkField extends StatefulWidget {
  final TemplateEditorController controller;
  final ThemeProvider theme;

  const _RemarkField({required this.controller, required this.theme});

  @override
  State<_RemarkField> createState() => _RemarkFieldState();
}

class _RemarkFieldState extends State<_RemarkField> {
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(
      text: widget.controller.draft.closingRemark ?? '',
    );
    widget.controller.addListener(_syncFromDraft);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromDraft);
    _text.dispose();
    super.dispose();
  }

  // After a format switch, discard or save, show the draft's remark.
  void _syncFromDraft() {
    final remark = widget.controller.draft.closingRemark ?? '';
    if (remark.trim() != _text.text.trim()) {
      _text.text = remark;
    }
  }

  void _set(String value) {
    widget.controller.update(
      (d) =>
          value.trim().isEmpty
              ? d.copyWith(clearClosingRemark: true)
              : d.copyWith(closingRemark: value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _text,
          maxLength: 120,
          maxLines: 2,
          minLines: 1,
          onChanged: _set,
          decoration: InputDecoration(
            hintText: 'e.g. Thank you for shopping with us',
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon:
                _text.text.isEmpty
                    ? null
                    : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _text.clear();
                        _set('');
                      },
                    ),
          ),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final suggestion in closingRemarkSuggestions)
              ActionChip(
                label: Text(
                  suggestion,
                  style: TextStyle(
                    fontSize: widget.theme.mobileTexts.b3.fontSize,
                  ),
                ),
                onPressed: () {
                  _text.text = suggestion;
                  _set(suggestion);
                },
              ),
          ],
        ),
      ],
    );
  }
}
