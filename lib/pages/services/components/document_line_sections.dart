import 'package:flutter/material.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/cart_sections.dart';
import 'package:stockall/providers/theme_provider.dart';

// A document's lines (receipt, invoice or order) as widgets: an
// "Items" heading before the items and a "Services" heading before
// the services when it has both; one list with no headings
// otherwise. Each group keeps its order. The headings look like the
// cart's (CartSectionHeading).
List<Widget> documentLineSections<T>({
  required List<T> lines,
  required bool Function(T line) isService,
  required ThemeProvider theme,
  required Widget Function(T line) line,
}) {
  final items = lines.where((l) => !isService(l)).toList();
  final services = lines.where(isService).toList();
  if (items.isEmpty || services.isEmpty) {
    return lines.map(line).toList();
  }
  return [
    CartSectionHeading(
      key: const ValueKey('documentSectionItems'),
      title: 'Items',
      theme: theme,
    ),
    ...items.map(line),
    CartSectionHeading(
      key: const ValueKey('documentSectionServices'),
      title: 'Services',
      theme: theme,
    ),
    ...services.map(line),
  ];
}
