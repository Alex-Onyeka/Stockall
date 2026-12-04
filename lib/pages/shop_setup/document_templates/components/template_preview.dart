import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/report_preview_sample.dart';
import 'package:stockall/services/documents/template_preview_samples.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';

// A live picture of the document the template prints: a sample document
// drawn with the real builders, turned into an image. Redrawn a moment
// after the last change; the previous picture stays up meanwhile.
class TemplatePreview extends StatefulWidget {
  final DocumentTemplate template;
  final TempShopClass shop;
  final Uint8List? logo;
  final bool logoIsWide;
  final String? reference;
  final PosPaper paper;

  const TemplatePreview({
    super.key,
    required this.template,
    required this.shop,
    required this.paper,
    this.logo,
    this.logoIsWide = false,
    this.reference,
  });

  @override
  State<TemplatePreview> createState() => _TemplatePreviewState();
}

class _TemplatePreviewState extends State<TemplatePreview> {
  Uint8List? _image;
  bool _rendering = false;
  bool _failed = false;
  Timer? _debounce;
  int _generation = 0;

  bool get _isRoll => widget.template.templateFormat == TemplateFormat.roll;

  @override
  void initState() {
    super.initState();
    _render();
  }

  @override
  void didUpdateWidget(covariant TemplatePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        !oldWidget.template.sameSettingsAs(widget.template) ||
        !identical(oldWidget.logo, widget.logo) ||
        oldWidget.logoIsWide != widget.logoIsWide ||
        oldWidget.paper != widget.paper;
    if (!changed) return;
    // A new format is a different picture: drop the old one at once.
    if (oldWidget.template.format != widget.template.format) {
      _image = null;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _render);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _render() async {
    final generation = ++_generation;
    setState(() {
      _rendering = true;
      _failed = false;
    });
    try {
      // Reports are drawn by the report builders themselves.
      final pdf =
          widget.template.type == TemplateDocType.report
              ? await reportPreviewPdf(
                template: widget.template,
                shop: widget.shop,
                paper: widget.paper,
                logo: widget.logo,
                logoIsWide: widget.logoIsWide,
              )
              : await templatePreviewPdf(
                template: widget.template,
                shop: widget.shop,
                paper: widget.paper,
                logo: widget.logo,
                logoIsWide: widget.logoIsWide,
                reference: widget.reference,
              );
      final raster =
          await Printing.raster(
            pdf,
            pages: const [0],
            dpi: _isRoll ? 160 : 110,
          ).first;
      final png = await raster.toPng();
      if (!mounted || generation != _generation) return;
      setState(() {
        _image = png;
        _rendering = false;
      });
    } catch (e, s) {
      await mainLocalLog(
        'Template preview failed: $e',
        error: e,
        stackTrace: s,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _rendering = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget page;
    if (_image == null) {
      page = Center(
        child:
            _failed
                ? Text(
                  'Preview unavailable',
                  style: TextStyle(color: Colors.grey.shade600),
                )
                : const CircularProgressIndicator(),
      );
    } else if (_isRoll) {
      // A roll is narrow and long: shown at a fixed width, scrolling.
      final width = widget.paper == PosPaper.mm58 ? 250.0 : 330.0;
      page = SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: _Paper(
            child: Image.memory(
              _image!,
              width: width,
              fit: BoxFit.fitWidth,
              gaplessPlayback: true,
            ),
          ),
        ),
      );
    } else {
      // The whole A4 page, scaled to fit.
      page = Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: _Paper(
            child: Image.memory(
              _image!,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        ),
      );
    }
    return Stack(
      children: [
        Positioned.fill(child: page),
        if (_rendering && _image != null)
          const Positioned(
            top: 10,
            right: 10,
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
      ],
    );
  }
}

class _Paper extends StatelessWidget {
  final Widget child;

  const _Paper({required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}
