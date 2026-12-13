import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_drafts/draft_items.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/services_provider.dart';

// A service sold from the cart travels as a TempProductClass
// snapshot, so the line's totals, cost, discount and VAT come
// from the existing TempCartItem methods. The snapshot is never
// managed (no stock) and has one unit with conversion 1, so a
// line's quantity is the service quantity (e.g. 2.5 hours).

// Fixed uuids: TempProductClass.getPricesList() and
// getUnitsList() make new uuids on every read when the lists are
// empty, so a line's priceUuid would never match.
String serviceUnitUuid(String serviceUuid) =>
    'svc-unit-$serviceUuid';

String servicePriceUuid(String serviceUuid) =>
    'svc-price-$serviceUuid';

// "Hour" for a unit-based service, "Service" otherwise.
String serviceUnitName(ServiceModel service) {
  final config = service.pricingConfig;
  final unitName = config.unitName?.trim() ?? '';
  return config.method == ServicePricingMethod.unitBased &&
          unitName.isNotEmpty
      ? unitName
      : 'Service';
}

bool serviceAllowsCustomPrice(ServiceModel service) =>
    service.setCustomPrice ||
    service.pricingMethodEnum == ServicePricingMethod.custom;

// The prices a line can be sold at: the service's own list when
// it uses multiple prices, otherwise one primary price.
List<ProductPricesClass> serviceCartPrices(
  ServiceModel service,
) {
  final own = service.pricesList ?? const [];
  if (service.useMultiplePrices && own.isNotEmpty) {
    final prices =
        own.map((price) => price.copyWith()).toList();
    if (!prices.any((price) => price.isPrimary)) {
      prices[0] = prices[0].copyWith(isPrimary: true);
    }
    return prices;
  }
  return [
    ProductPricesClass(
      uuid: servicePriceUuid(service.uuid),
      staffUuid: null,
      createdAt: service.createdAt,
      staffName: null,
      priceValue: service.pricingConfig.price,
      name: 'Price',
      isPrimary: true,
      itemUuid: service.uuid,
    ),
  ];
}

// The snapshot a cart line carries for [service].
TempProductClass serviceCartProduct(ServiceModel service) {
  final unitName = serviceUnitName(service);
  final departments = service.effectiveDepartmentUuids;
  return TempProductClass(
    uuid: service.uuid,
    name: service.name,
    shopId: service.shopId,
    barcode: null,
    unit: unitName,
    isRefundable: false,
    costPrice: service.cost,
    sellingPrice: service.effectivePrice,
    discount: null,
    quantity: null,
    setCustomPrice: serviceAllowsCustomPrice(service),
    departmentName: null,
    departmentUuid:
        departments.isNotEmpty ? departments.first : null,
    departmentUuids: List<String>.from(departments),
    isManaged: false,
    groupUnit: null,
    qttyPerGroup: null,
    wholeSalePrice: null,
    storageUuid: null,
    categories: List<String>.from(service.categories ?? []),
    useGroupUnit: false,
    unitsList: [
      ProductUnitsClass(
        uuid: serviceUnitUuid(service.uuid),
        staffUuid: null,
        createdAt: service.createdAt,
        staffName: null,
        conversion: 1,
        name: unitName,
        isPrimary: true,
        productUuid: service.uuid,
      ),
    ],
    pricesList: serviceCartPrices(service),
    widthDimension: null,
    heightDimension: null,
    quantityType: 1,
    manageSalesWastage: false,
  );
}

// A cart line selling [service]. [customPrice] is per unit (per
// service when the price is fixed).
TempCartItem serviceCartLine({
  required ServiceModel service,
  required double quantity,
  String? priceUuid,
  double? customPrice,
  double? discount,
  double? fixedDiscount,
  String? uuid,
  DateTime? scheduledStart,
  DateTime? scheduledEnd,
  ServiceStaffAssignment? assignedStaff,
}) {
  final product = serviceCartProduct(service);
  final prices = product.pricesList ?? const [];
  final selectedPrice =
      prices
          .where((price) => price.uuid == priceUuid)
          .firstOrNull ??
      prices.where((price) => price.isPrimary).firstOrNull;
  return TempCartItem(
    item: product,
    itemUuid: service.uuid,
    serviceUuid: service.uuid,
    quantity: quantity,
    discount: discount,
    fixedDiscount: fixedDiscount,
    customPrice: customPrice,
    setCustomPrice: customPrice != null,
    addToStock: false,
    setTotalPrice: false,
    useWholeSalePrice: false,
    useGroupQuantity: false,
    qttyPerGroup: null,
    isVoid: false,
    uuid: uuid ?? uuidGen(),
    unitUuid: serviceUnitUuid(service.uuid),
    priceUuid: selectedPrice?.uuid,
    widthDimension: null,
    heightDimension: null,
    quantityType: 1,
    manageSalesWastage: null,
    isPercentageWastage: null,
    wastageAmount: null,
    scheduledStart: scheduledStart,
    scheduledEnd: scheduledEnd,
    assignedStaffType: assignedStaff?.staffType.value,
    assignedStaffId: assignedStaff?.effectiveId,
    assignedStaffName: assignedStaff?.staffName,
  );
}

ServiceModel? findService(String? serviceUuid) {
  if (serviceUuid == null) return null;
  return ServicesProvider().services
      .where((service) => service.uuid == serviceUuid)
      .firstOrNull;
}

// The status a new sale of the service starts at, or null when
// it has none (or the service is no longer on this device).
String? serviceStartingStatus(String? serviceUuid) {
  return findService(serviceUuid)?.startingStatus?.key;
}

// Status for a service line being saved: a line already saved
// with the same uuid keeps its status; a new line starts at Booked
// when it has an appointment time, otherwise at the service's
// starting status.
String? serviceLineStatus({
  required String? serviceUuid,
  required String? lineUuid,
  DateTime? scheduledStart,
  Iterable<TempProductSaleRecord> previousLines = const [],
}) {
  if (serviceUuid == null) return null;
  for (final previous in previousLines) {
    if (previous.uuid == lineUuid &&
        previous.serviceUuid == serviceUuid) {
      return statusAfterTimeChange(
        status: previous.serviceStatus,
        oldStart: previous.scheduledStart,
        newStart: scheduledStart,
        walkInStatus: serviceStartingStatus(serviceUuid),
      );
    }
  }
  return scheduledStart != null
      ? ServiceStatusCatalog.booked.key
      : serviceStartingStatus(serviceUuid);
}

// serviceLineStatus for an order's line. Only appointments get a
// status before delivery; a walk-in service still starts when it is
// delivered.
String? orderLineServiceStatus({
  required TempCartItem line,
  OrderItems? previous,
}) {
  if (!line.isServiceLine) return null;
  if (previous != null &&
      previous.serviceUuid == line.serviceUuid) {
    return statusAfterTimeChange(
      status: previous.serviceStatus,
      oldStart: previous.scheduledStart,
      newStart: line.scheduledStart,
      walkInStatus: null,
    );
  }
  return line.scheduledStart != null
      ? ServiceStatusCatalog.booked.key
      : null;
}

// A saved line keeps its [status] while its time is the same. A new
// time makes it Booked again; a Booked line that loses its time is a
// walk-in again.
String? statusAfterTimeChange({
  required String? status,
  required DateTime? oldStart,
  required DateTime? newStart,
  required String? walkInStatus,
}) {
  if (oldStart == null && newStart == null) return status;
  if (newStart == null) {
    return status == ServiceStatusCatalog.booked.key
        ? walkInStatus
        : status;
  }
  if (oldStart != null && oldStart.isAtSameMomentAs(newStart)) {
    return status;
  }
  return ServiceStatusCatalog.booked.key;
}

// The snapshot for a saved service line coming back into a cart
// (receipt, invoice, order or draft edit). The live service when
// it still exists, with the line's unit and price added back if
// they were removed; otherwise rebuilt from the saved line. The
// uuid stays the service's.
TempProductClass serviceLineProduct({
  required String serviceUuid,
  required String name,
  required int shopId,
  required String? unit,
  required String? unitUuid,
  required List<ProductUnitsClass>? units,
  required String? priceUuid,
  required List<ProductPricesClass>? prices,
  required double? costPerUnit,
  required bool setCustomPrice,
  String? departmentUuid,
  String? departmentName,
  void Function(String message)? onMissing,
}) {
  final live = findService(serviceUuid);
  if (live != null) {
    return serviceCartProduct(live).withLineSnapshot(
      unitUuids: [unitUuid],
      snapshotUnits: units,
      priceUuid: priceUuid,
      snapshotPrices: prices,
      onMissing: onMissing,
    );
  }
  final savedUnits =
      (units ?? const <ProductUnitsClass>[])
          .map((item) => item.copyWith())
          .toList();
  final savedPrices =
      (prices ?? const <ProductPricesClass>[])
          .map((item) => item.copyWith())
          .toList();
  final unitName =
      (unit == null || unit.trim().isEmpty)
          ? 'Service'
          : unit;
  return TempProductClass(
    uuid: serviceUuid,
    name: name,
    shopId: shopId,
    unit: unitName,
    isRefundable: false,
    costPrice: costPerUnit ?? 0,
    sellingPrice:
        savedPrices
            .where((price) => price.isPrimary)
            .firstOrNull
            ?.priceValue,
    discount: null,
    quantity: null,
    setCustomPrice: setCustomPrice,
    departmentName: departmentName,
    departmentUuid: departmentUuid,
    isManaged: false,
    groupUnit: null,
    qttyPerGroup: null,
    wholeSalePrice: null,
    storageUuid: null,
    categories: [],
    useGroupUnit: false,
    unitsList:
        savedUnits.isNotEmpty
            ? savedUnits
            : [
              ProductUnitsClass(
                uuid: unitUuid ?? serviceUnitUuid(serviceUuid),
                staffUuid: null,
                createdAt: DateTime.now(),
                staffName: null,
                conversion: 1,
                name: unitName,
                isPrimary: true,
                productUuid: serviceUuid,
              ),
            ],
    pricesList: savedPrices,
    widthDimension: null,
    heightDimension: null,
    quantityType: 1,
    manageSalesWastage: false,
  );
}

// serviceLineProduct for a saved receipt or invoice line. Its
// costPrice is the line's total cost, so the cost per unit is
// costPrice / quantity.
TempProductClass serviceSaleRecordProduct(
  TempProductSaleRecord record,
) {
  return serviceLineProduct(
    serviceUuid: record.serviceUuid!,
    name: record.productName,
    shopId: record.shopId,
    unit: record.unit,
    unitUuid: record.unitUuid,
    units: record.unitsList,
    priceUuid: record.priceUuid,
    prices: record.pricesList,
    costPerUnit:
        record.quantity > 0 && record.costPrice != null
            ? record.costPrice! / record.quantity
            : null,
    setCustomPrice: record.customPriceSet,
    departmentUuid: record.departmentUuid,
    departmentName: record.departmentName,
    onMissing: (message) => mainLocalLog(message),
  );
}

// serviceLineProduct for a saved order line (cost is per unit).
TempProductClass serviceOrderItemProduct(OrderItems record) {
  return serviceLineProduct(
    serviceUuid: record.serviceUuid!,
    name: record.productName,
    shopId: shopId(),
    unit: record.unit,
    unitUuid: record.unitUuid,
    units: record.unitsList,
    priceUuid: record.priceUuid,
    prices: record.pricesList,
    costPerUnit: record.costPrice,
    setCustomPrice: record.customPriceSet,
    departmentUuid: record.departmentUuid,
    departmentName: record.departmentName,
    onMissing: (message) => mainLocalLog(message),
  );
}

// serviceLineProduct for a saved draft line (cost is per unit).
TempProductClass serviceDraftItemProduct(DraftItems record) {
  return serviceLineProduct(
    serviceUuid: record.serviceUuid!,
    name: record.productName,
    shopId: shopId(),
    unit: record.unit,
    unitUuid: record.unitUuid,
    units: record.unitsList,
    priceUuid: record.priceUuid,
    prices: record.pricesList,
    costPerUnit: record.costPrice,
    setCustomPrice: record.setCustomPrice,
    onMissing: (message) => mainLocalLog(message),
  );
}
