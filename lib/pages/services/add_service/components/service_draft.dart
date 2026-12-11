import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

// The statuses a new service starts with, on Add Service and on each
// card of Add Multiple.
List<ServiceStatusDefinition> defaultNewServiceStatuses() => [
  ServiceStatusCatalog.available,
  ServiceStatusCatalog.unavailable,
  ServiceStatusCatalog.booked,
  ServiceStatusCatalog.inProgress,
  ServiceStatusCatalog.completed,
  ServiceStatusCatalog.cancelled,
];

// One card of Add Service's "Add Multiple" mode, as RoomDraft is for
// Add Room. Kept outside the card widget so the list can build cards
// lazily: a card scrolled away and back keeps what was typed.
class ServiceDraft {
  // Also the new service's uuid (its price points at it).
  final String uuid = uuidGen();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController priceController = TextEditingController();
  final TextEditingController costController = TextEditingController();
  final FocusNode nameFocus = FocusNode();
  ServicePricingMethod method = ServicePricingMethod.fixed;
  String unitName = '';
  bool allowCustomPrice = false;
  bool isExpanded = true;

  bool get isUnitBased => method == ServicePricingMethod.unitBased;

  ServiceBatchEntry toEntry() => ServiceBatchEntry(
    name: nameController.text,
    hasPrice: priceController.text.trim().isNotEmpty,
    hasCost: costController.text.trim().isNotEmpty,
    isUnitBased: isUnitBased,
    unitName: unitName,
  );

  // A name, a price or a cost. The choices alone don't count.
  bool get hasContent => !toEntry().isBlank;

  static double? _parse(TextEditingController controller) {
    final text = controller.text.replaceAll(',', '').trim();
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  // The service this card creates. Everything not on the card gets
  // the same default as a single add: available, in [departments], no
  // categories or description, one price, no scheduling, the default
  // statuses.
  ServiceModel toService({
    required int shopId,
    required List<String> departments,
    required DateTime now,
  }) {
    final price = _parse(priceController);
    final model = ServiceModel(
      uuid: uuid,
      shopId: shopId,
      name: nameController.text.trim(),
      categories: [],
      departmentUuids: [...departments],
      cost: _parse(costController) ?? 0.0,
      setCustomPrice: allowCustomPrice,
      useMultiplePrices: false,
      pricesList: ProductPricesClass.singlePriceList(
        prices: const [],
        priceValue: price,
        newPrice: () => returnData().newPrimaryPrice(uuid),
      ),
      enableScheduling: false,
      status: ServiceStatus.available.value,
      createdAt: now,
      updatedAt: now,
    );
    model.applyPricingConfig(
      isUnitBased
          ? ServicePricingConfig.unitBased(
            unitName: unitName.trim(),
            unitPrice: price ?? 0.0,
          )
          : ServicePricingConfig.fixed(price: price ?? 0.0),
    );
    model.allowedStatuses = defaultNewServiceStatuses();
    return model;
  }

  void dispose() {
    nameController.dispose();
    priceController.dispose();
    costController.dispose();
    nameFocus.dispose();
  }
}

// After a batch create: [keep] the cards whose service failed
// ([failed] uuids, from ServicesProvider.createServices), in order,
// and [drop] the rest (created, or blank), so a retry doesn't create
// the others twice.
({List<ServiceDraft> keep, List<ServiceDraft> drop}) splitFailedDrafts(
  List<ServiceDraft> drafts,
  List<String> failed,
) => (
  keep: drafts.where((d) => failed.contains(d.uuid)).toList(),
  drop: drafts.where((d) => !failed.contains(d.uuid)).toList(),
);

class ServiceBatchEntry {
  final String name;
  final bool hasPrice;
  final bool hasCost;
  final bool isUnitBased;
  final String unitName;

  const ServiceBatchEntry({
    required this.name,
    this.hasPrice = false,
    this.hasCost = false,
    this.isUnitBased = false,
    this.unitName = '',
  });

  // No name, price or cost: skipped on create, and removed or cleared
  // without asking.
  bool get isBlank => name.trim().isEmpty && !hasPrice && !hasCost;
}

// Error for the whole batch, or null when valid, as validateRoomBatch
// does for rooms. Cards are numbered from 1 in list order (blank ones
// included, as on screen). Blank cards are skipped. Names are compared
// trimmed and ignoring case, within the batch and against
// [existingNames] (every service in the shop).
String? validateServiceBatch({
  required List<ServiceBatchEntry> entries,
  required Iterable<String> existingNames,
}) {
  String key(String name) => name.trim().toLowerCase();

  final filled = <int>[
    for (var i = 0; i < entries.length; i++)
      if (!entries[i].isBlank) i,
  ];
  if (filled.isEmpty) {
    return 'Add at least one service. Enter a name for each service you want to create.';
  }

  for (final i in filled) {
    if (entries[i].name.trim().isEmpty) {
      return 'Service ${i + 1} has no name. Enter a name, or remove the service.';
    }
  }

  for (final i in filled) {
    if (entries[i].isUnitBased && entries[i].unitName.trim().isEmpty) {
      return 'Service ${i + 1} is Unit-Based and needs a unit (e.g. Hour, KM, Day).';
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
      return 'Services $list are ${cards.length == 2 ? 'both' : 'all'} named "${entries[cards.first].name.trim()}". Each service needs its own name.';
    }
  }

  final existing = existingNames.map(key).toSet();
  for (final i in filled) {
    if (existing.contains(key(entries[i].name))) {
      return 'A service named "${entries[i].name.trim()}" already exists (Service ${i + 1}). Choose another name.';
    }
  }
  return null;
}
