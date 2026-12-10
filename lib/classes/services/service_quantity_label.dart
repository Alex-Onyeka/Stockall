import 'package:intl/intl.dart';

// A service line's quantity with its unit, as the screens and the
// printed documents show it: "1 Hour", "2.5 Hours", "3 Services".
// No app imports, so the document builders can use it.

final NumberFormat _quantity = NumberFormat('#,###.###');

// "1 Hour", "2.5 Hours", "3 Services".
String serviceQuantityLabel(double quantity, String? unit) =>
    '${_quantity.format(quantity)} ${serviceUnitLabel(quantity, unit)}';

// The unit for [quantity]: "Hour" for 1, "Hours" otherwise.
String serviceUnitLabel(double quantity, String? unit) {
  final name =
      (unit == null || unit.trim().isEmpty || unit == 'Others')
          ? 'Unit'
          : unit.trim();
  return quantity == 1 ? name : pluralUnit(name);
}

String pluralUnit(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('s') ||
      lower.endsWith('x') ||
      lower.endsWith('z') ||
      lower.endsWith('ch') ||
      lower.endsWith('sh')) {
    // "Hours" stays as it is; "Box" → "Boxes".
    if (lower.endsWith('s') && !lower.endsWith('ss')) return name;
    return '${name}es';
  }
  if (lower.length > 1 &&
      lower.endsWith('y') &&
      !'aeiou'.contains(lower[lower.length - 2])) {
    return '${name.substring(0, name.length - 1)}ies';
  }
  return '${name}s';
}
