import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/providers/theme_provider.dart';

// One row of a cart list: a section heading or a line.
class CartSectionEntry {
  final String? heading;
  final TempCartItem? line;

  const CartSectionEntry.heading(String this.heading)
    : line = null;
  const CartSectionEntry.line(TempCartItem this.line)
    : heading = null;

  bool get isHeading => heading != null;
}

// [lines] with an "Items" heading before the items and a
// "Services" heading before the services, only when the cart has
// both. Each group keeps the order it had in [lines].
List<CartSectionEntry> cartSectionEntries(
  List<TempCartItem> lines,
) {
  final items = lines.where((line) => !line.isServiceLine);
  final services = lines.where((line) => line.isServiceLine);
  if (items.isEmpty || services.isEmpty) {
    return lines.map(CartSectionEntry.line).toList();
  }
  return [
    const CartSectionEntry.heading('Items'),
    ...items.map(CartSectionEntry.line),
    const CartSectionEntry.heading('Services'),
    ...services.map(CartSectionEntry.line),
  ];
}

class CartSectionHeading extends StatelessWidget {
  final String title;
  final ThemeProvider theme;

  const CartSectionHeading({
    super.key,
    required this.title,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
      child: Row(
        spacing: 8,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}
