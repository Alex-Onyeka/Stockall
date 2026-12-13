import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

/// One card of Add Product's "Add Multiple" mode, matching ServiceDraft
/// for Add Service. Kept outside the card widget so the list can build
/// cards lazily: a card scrolled away and back keeps what was typed.
class ProductDraft {
  final String uuid = uuidGen();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController costController = TextEditingController();
  final TextEditingController sellingController = TextEditingController();
  final TextEditingController quantityController = TextEditingController();
  final FocusNode nameFocus = FocusNode();

  String unitName = '';
  bool isManaged = true;
  bool allowCustomPrice = false;
  bool isExpanded = true;

  ProductBatchEntry toEntry() => ProductBatchEntry(
    name: nameController.text,
    costText: costController.text,
    sellingText: sellingController.text,
    quantityText: quantityController.text,
  );

  // Any typed text counts as content; toggle choices alone do not.
  bool get hasContent => !toEntry().isBlank;

  static double? parseNumber(String raw) {
    final text = raw.replaceAll(',', '').trim();
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  /// Builds the [TempProductClass] for this card using the same defaults
  /// as single-item creation for fields not shown on the card.
  TempProductClass toProduct({
    required int shopId,
    required String? departmentUuid,
    required String? departmentName,
    required DateTime now,
  }) {
    final effectiveUnit =
        unitName.trim().isNotEmpty ? unitName.trim() : 'Unit(s)';
    final costPrice = parseNumber(costController.text) ?? 0;
    final sellingPrice = parseNumber(sellingController.text);
    final initialQty =
        isManaged ? (parseNumber(quantityController.text) ?? 0) : 0.0;

    final unitsList = [
      ProductUnitsClass(
        uuid: uuidGen(),
        staffUuid: currentUser().userId,
        createdAt: now,
        staffName: currentUser().name,
        conversion: 1,
        name: effectiveUnit,
        isPrimary: true,
        productUuid: uuid,
      ),
    ];

    return TempProductClass(
      uuid: uuid,
      shopId: shopId,
      name: nameController.text.trim(),
      unit: effectiveUnit,
      groupUnit: 'Group(s)',
      qttyPerGroup: null,
      useGroupUnit: false,
      costPrice: costPrice,
      sellingPrice: sellingPrice,
      wholeSalePrice: null,
      quantity: initialQty,
      lowQtty: 10,
      isManaged: isManaged,
      setCustomPrice: allowCustomPrice,
      isRefundable: false,
      quantityType: 1,
      widthDimension: null,
      heightDimension: null,
      manageSalesWastage: false,
      deriveQuantityFromPrice: false,
      categories: [],
      storageUuid: null,
      departmentUuid: departmentUuid,
      departmentName: departmentName,
      departmentUuids:
          departmentUuid != null ? [departmentUuid] : [],
      globalProductId: uuidGen(),
      globalDepartmentProductId: uuidGen(),
      unitsList: unitsList,
      pricesList: ProductPricesClass.getPricesList(
        itemUuid: uuid,
        price: sellingPrice,
        tempPricesList: null,
      ),
      createdAt: now,
      updatedAt: now,
    );
  }

  void dispose() {
    nameController.dispose();
    costController.dispose();
    sellingController.dispose();
    quantityController.dispose();
    nameFocus.dispose();
  }
}

/// Splits drafts after a batch create so only failed ones stay on screen
/// for retry while succeeded and blank cards are disposed.
({List<ProductDraft> keep, List<ProductDraft> drop}) splitFailedProductDrafts(
  List<ProductDraft> drafts,
  List<String> failed,
) => (
  keep: drafts.where((d) => failed.contains(d.uuid)).toList(),
  drop: drafts.where((d) => !failed.contains(d.uuid)).toList(),
);

class ProductBatchEntry {
  final String name;
  final String costText;
  final String sellingText;
  final String quantityText;

  const ProductBatchEntry({
    required this.name,
    this.costText = '',
    this.sellingText = '',
    this.quantityText = '',
  });

  bool get isBlank =>
      name.trim().isEmpty &&
      costText.trim().isEmpty &&
      sellingText.trim().isEmpty &&
      quantityText.trim().isEmpty;
}

/// Validates a batch of product cards.
/// Returns an error message when invalid, or null when valid.
/// Blank cards are skipped. Duplicate names within the batch are blocked.
String? validateProductBatch({
  required List<ProductBatchEntry> entries,
}) {
  String key(String name) => name.trim().toLowerCase();

  final filled = <int>[
    for (var i = 0; i < entries.length; i++)
      if (!entries[i].isBlank) i,
  ];
  if (filled.isEmpty) {
    return 'Add at least one item. Enter a name for each item you want to create.';
  }

  for (final i in filled) {
    if (entries[i].name.trim().isEmpty) {
      return 'Item ${i + 1} has no name. Enter a name, or remove the item.';
    }
  }

  for (final i in filled) {
    final qtyText = entries[i].quantityText.trim();
    if (qtyText.isNotEmpty) {
      final qty = ProductDraft.parseNumber(qtyText);
      if (qty == null || qty < 0) {
        return 'Item ${i + 1} has an invalid quantity. Enter 0 or a positive number.';
      }
    }
  }

  final byName = <String, List<int>>{};
  for (final i in filled) {
    byName.putIfAbsent(key(entries[i].name), () => []).add(i);
  }
  for (final cards in byName.values) {
    if (cards.length > 1) {
      final numbers = cards.map((i) => '${i + 1}').toList();
      final list =
          '${numbers.sublist(0, numbers.length - 1).join(', ')} and ${numbers.last}';
      return 'Items $list are ${cards.length == 2 ? 'both' : 'all'} named "${entries[cards.first].name.trim()}". Each item needs its own name.';
    }
  }

  return null;
}

/// Returns names in [entries] that already exist in [existingNames]
/// (case-insensitive), so the confirmation dialog can warn the user.
List<String> findDuplicateExistingProductNames({
  required List<ProductBatchEntry> entries,
  required Iterable<String> existingNames,
}) {
  final existing =
      existingNames.map((n) => n.trim().toLowerCase()).toSet();
  final duplicates = <String>[];
  for (final entry in entries) {
    if (entry.isBlank) continue;
    final trimmed = entry.name.trim();
    if (trimmed.isNotEmpty &&
        existing.contains(trimmed.toLowerCase())) {
      duplicates.add(trimmed);
    }
  }
  return duplicates;
}
