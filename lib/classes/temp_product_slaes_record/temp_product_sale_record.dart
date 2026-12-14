import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

part 'temp_product_sale_record.g.dart';

@HiveType(typeId: 6)
class TempProductSaleRecord with ServiceLineDetails {
  @HiveField(0)
  int? productRecordId;

  @HiveField(1)
  DateTime createdAt;

  @HiveField(2)
  final int? productId;

  @HiveField(3)
  String productName;

  @HiveField(4)
  int shopId;

  @HiveField(5)
  String staffId;

  @HiveField(6)
  int? customerId;

  @HiveField(7)
  String? customerName;

  @HiveField(8)
  String? staffName;

  @HiveField(9)
  int? recepitId;

  @HiveField(10)
  double? discount;

  @HiveField(11)
  double quantity;

  @HiveField(12)
  double revenue;

  @HiveField(13)
  double? discountedAmount;

  @HiveField(14)
  double? originalCost;

  @HiveField(15)
  double? costPrice;

  @HiveField(16)
  bool customPriceSet;

  @HiveField(17)
  String? departmentName;

  @HiveField(18)
  String? departmentUuid;

  @HiveField(19)
  bool? addToStock;

  @HiveField(20)
  String? uuid;

  @HiveField(21)
  String? productUuid;

  @HiveField(22)
  String? customerUuid;

  @HiveField(23)
  String? receiptUuid;

  @HiveField(24)
  bool? isProductManaged;

  @HiveField(25)
  bool? setTotalPrice;

  @HiveField(26)
  String? invoiceUuid;

  @HiveField(27)
  double? fixedDiscount;

  @HiveField(28)
  String? unit;

  @HiveField(29)
  bool? useWholeSalePrice;

  @HiveField(30)
  bool? useGroupQuantity;

  @HiveField(31)
  double? qttyPerGroup;

  @HiveField(32)
  bool? isVoid;

  @HiveField(33)
  List<ProductUnitsClass>? unitsList;

  @HiveField(34)
  String? unitUuid;

  @HiveField(35)
  List<ProductPricesClass>? pricesList;

  @HiveField(36)
  String? priceUuid;

  @HiveField(37)
  double? widthDimension;

  @HiveField(38)
  double? heightDimension;

  @HiveField(39)
  int? quantityType;

  @HiveField(40)
  bool? manageSalesWastage;

  @HiveField(41)
  bool? isPercentageWastage;

  @HiveField(42)
  double? wastageAmount;

  // Unit the fixed wastage amount was entered in. Null on lines
  // from before wastage units: their fixed amount is area.
  @HiveField(43)
  String? wastageUnitUuid;

  @HiveField(44)
  String? dimensionUnit;

  @HiveField(45)
  double? dimensionUnitConversion;

  @HiveField(46)
  String? voidReason;

  // The service this line sold, or null for an item line.
  @override
  @HiveField(47)
  String? serviceUuid;

  // Status key of a service line (e.g. 'pending'), or null.
  @HiveField(48)
  String? serviceStatus;

  // Field 49 is reserved for group sales.

  // Appointment time and staff member of a service line.
  @override
  @HiveField(50)
  DateTime? scheduledStart;

  @override
  @HiveField(51)
  DateTime? scheduledEnd;

  @override
  @HiveField(52)
  String? assignedStaffType;

  @override
  @HiveField(53)
  String? assignedStaffId;

  @override
  @HiveField(54)
  String? assignedStaffName;

  // The order line (OrderItems.uuid) this line was delivered from.
  @HiveField(55)
  String? orderLineUuid;

  // What became of this service's money when it was cancelled or the
  // customer didn't show up (ServiceSettlement.toJson), or null.
  @override
  @HiveField(56)
  Map<String, dynamic>? serviceSettlement;

  TempProductSaleRecord({
    this.productRecordId,
    required this.createdAt,
    required this.productId,
    required this.productName,
    required this.shopId,
    required this.staffId,
    this.customerId,
    this.customerName,
    required String? staffName,
    required this.recepitId,
    required this.quantity,
    required this.revenue,
    required this.discountedAmount,
    required this.originalCost,
    required this.discount,
    this.costPrice,
    required this.customPriceSet,
    required this.departmentName,
    required this.departmentUuid,
    this.addToStock,
    this.uuid,
    this.productUuid,
    this.customerUuid,
    this.receiptUuid,
    required this.isProductManaged,
    this.setTotalPrice,
    this.invoiceUuid,
    this.fixedDiscount,
    this.unit,
    this.useWholeSalePrice,
    required this.useGroupQuantity,
    required this.qttyPerGroup,
    required this.isVoid,
    required this.unitsList,
    required this.unitUuid,
    required this.pricesList,
    required this.priceUuid,
    required this.widthDimension,
    required this.heightDimension,
    required this.quantityType,
    required this.manageSalesWastage,
    required this.isPercentageWastage,
    required this.wastageAmount,
    this.wastageUnitUuid,
    this.dimensionUnit,
    this.dimensionUnitConversion,
    this.voidReason,
    this.serviceUuid,
    this.serviceStatus,
    this.scheduledStart,
    this.scheduledEnd,
    this.assignedStaffType,
    this.assignedStaffId,
    this.assignedStaffName,
    this.orderLineUuid,
    this.serviceSettlement,
  }) : staffName = cleanCashierName(staffName);

  bool get isServiceLine => serviceUuid != null;

  factory TempProductSaleRecord.fromJson(
    Map<String, dynamic> json,
  ) {
    return TempProductSaleRecord(
      productRecordId: json['product_record_id'] as int?,
      createdAt: DateTime.parse(
        json['created_at'] as String,
      ),
      productId: json['product_id'] as int?,
      productName: json['product_name'] as String,
      shopId: json['shop_id'] as int,
      staffId: json['staff_id'] as String,
      customerId: json['customer_id'] as int?,
      customerName: json['customer_name'] as String?,
      staffName: json['staff_name'] as String?,
      recepitId: json['recepit_id'] as int?,
      discount: (json['discount'] as num?)?.toDouble(),
      quantity: (json['quantity'] as num).toDouble(),
      revenue: (json['revenue'] as num).toDouble(),
      discountedAmount:
          (json['discounted_amount'] as num?)?.toDouble(),
      originalCost:
          (json['original_cost'] as num?)?.toDouble(),
      costPrice: (json['cost_price'] as num?)?.toDouble(),
      customPriceSet: json['custom_price_set'] as bool,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      uuid: json['uuid'] as String?,
      productUuid: json['product_uuid'] as String?,
      customerUuid: json['customer_uuid'] as String?,
      receiptUuid: json['receipt_uuid'] as String?,
      isProductManaged: json['is_product_managed'] as bool?,
      setTotalPrice: json['set_total_price'] as bool?,
      invoiceUuid: json['invoice_uuid'] as String?,
      fixedDiscount:
          (json['fixed_discount'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      useWholeSalePrice: json['use_whole_sale_price'],
      useGroupQuantity: json['sell_group'],
      qttyPerGroup:
          (json['qtty_per_group'] as num?)?.toDouble(),
      isVoid: json['is_void'] as bool?,
      unitsList:
          (json['units_list'] as List<dynamic>? ?? [])
              .map(
                (item) => ProductUnitsClass.fromJson(
                  item as Map<String, dynamic>,
                ),
              )
              .toList(),
      unitUuid: json['unit_uuid'] as String?,
      pricesList:
          (json['prices_list'] as List<dynamic>? ?? [])
              .map(
                (item) => ProductPricesClass.fromJson(
                  item as Map<String, dynamic>,
                ),
              )
              .toList(),
      priceUuid: json['price_uuid'] as String?,
      widthDimension:
          (json['width_dimension'] as num?)?.toDouble(),
      heightDimension:
          (json['height_dimension'] as num?)?.toDouble(),
      quantityType: json['quantity_type'] as int?,
      manageSalesWastage:
          json['manage_sales_wastage'] as bool?,
      isPercentageWastage:
          json['is_percentage_wastage'] as bool?,
      wastageAmount:
          (json['wastage_amount'] as num?)?.toDouble(),
      wastageUnitUuid: json['wastage_unit_uuid'] as String?,
      dimensionUnit: json['dimension_unit'] as String?,
      dimensionUnitConversion:
          (json['dimension_unit_conversion'] as num?)
              ?.toDouble(),
      voidReason: json['void_reason'] as String?,
      serviceUuid: json['service_uuid'] as String?,
      serviceStatus: json['service_status'] as String?,
      scheduledStart: serviceTimeFromJson(
        json['scheduled_start'],
      ),
      scheduledEnd: serviceTimeFromJson(
        json['scheduled_end'],
      ),
      assignedStaffType:
          json['assigned_staff_type'] as String?,
      assignedStaffId:
          json['assigned_staff_id'] as String?,
      assignedStaffName:
          json['assigned_staff_name'] as String?,
      serviceSettlement: settlementFromJson(
        json['service_settlement'],
      ),
      orderLineUuid: json['order_line_uuid'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'created_at': createdAt.toIso8601String(),
      'product_id': productId,
      'product_name': productName,
      'shop_id': shopId,
      'staff_id': staffId,
      'customer_id': customerId,
      'customer_name': customerName,
      'staff_name': staffName,
      'recepit_id': recepitId,
      'discount': discount,
      'quantity': quantity,
      'revenue': revenue,
      'discounted_amount': discountedAmount,
      'original_cost': originalCost,
      'cost_price': costPrice,
      'custom_price_set': customPriceSet,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'uuid': uuid,
      'product_uuid': productUuid,
      'receipt_uuid': receiptUuid,
      'customer_uuid': customerUuid,
      'is_product_managed': isProductManaged,
      'set_total_price': setTotalPrice,
      'invoice_uuid': invoiceUuid,
      'fixed_discount': fixedDiscount,
      'unit': unit,
      'use_whole_sale_price': useWholeSalePrice,
      'sell_group': useGroupQuantity,
      'qtty_per_group': qttyPerGroup,
      'is_void': isVoid,
      'units_list': ProductUnitsClass.getUnitList(
        tempUnitList: unitsList,
        productUuid: productUuid,
      ),
      'unit_uuid': unitUuid,
      'prices_list': ProductPricesClass.getPricesList(
        tempPricesList: pricesList,
        itemUuid: productUuid,
      ),
      'price_uuid': priceUuid,
      'width_dimension': widthDimension,
      'height_dimension': heightDimension,
      'quantity_type': quantityType,
      'manage_sales_wastage': manageSalesWastage,
      'is_percentage_wastage': isPercentageWastage,
      'wastage_amount': wastageAmount,
      'wastage_unit_uuid': wastageUnitUuid,
      'dimension_unit': dimensionUnit,
      'dimension_unit_conversion': dimensionUnitConversion,
      if (voidReason != null && voidReason!.isNotEmpty)
        'void_reason': voidReason,
      'service_uuid': serviceUuid,
      'service_status': serviceStatus,
      ...serviceDetailsToJson(),
      if (orderLineUuid != null) 'order_line_uuid': orderLineUuid,
    };
  }

  // Lines stored in a receipt's or invoice's `items` column.
  // created_at is written in UTC so the stored string keeps its offset.
  static List<Map<String, dynamic>> itemsToJson(
    List<TempProductSaleRecord> items,
  ) {
    return items
        .map(
          (item) => {
            ...item.toJson(),
            'created_at':
                item.createdAt.toUtc().toIso8601String(),
          },
        )
        .toList();
  }

  // Null when missing, empty or unreadable, so the document is treated
  // like one saved before items existed.
  static List<TempProductSaleRecord>? itemsFromJson(
    dynamic json,
  ) {
    if (json is! List || json.isEmpty) {
      return null;
    }
    try {
      return json.map((item) {
        final record = TempProductSaleRecord.fromJson(
          Map<String, dynamic>.from(item as Map),
        );
        record.createdAt = record.createdAt.toLocal();
        return record;
      }).toList();
    } catch (_) {
      return null;
    }
  }

  TempProductSaleRecord copy({
    int? productRecordId,
    DateTime? createdAt,
    int? productId,
    String? productName,
    int? shopId,
    String? staffId,
    int? customerId,
    String? customerName,
    String? staffName,
    int? recepitId,
    double? discount,
    double? quantity,
    double? revenue,
    double? discountedAmount,
    double? originalCost,
    double? costPrice,
    bool? customPriceSet,
    String? departmentName,
    String? departmentUuid,
    bool? addToStock,
    String? uuid,
    String? productUuid,
    String? customerUuid,
    String? receiptUuid,
    String? invoiceUuid,
    double? fixedDiscount,
    bool? isProductManaged,
    bool? setTotalPrice,
    String? unit,
    bool? useWholeSalePrice,
    bool? useGroupQuantity,
    double? qttyPerGroup,
    bool? isVoid,
    List<ProductUnitsClass>? unitsList,
    String? unitUuid,
    List<ProductPricesClass>? pricesList,
    String? priceUuid,
    double? widthDimension,
    double? heightDimension,
    int? quantityType,
    bool? manageSalesWastage,
    bool? isPercentageWastage,
    double? wastageAmount,
    String? wastageUnitUuid,
    String? voidReason,
    String? serviceUuid,
    String? serviceStatus,
    DateTime? scheduledStart,
    DateTime? scheduledEnd,
    String? assignedStaffType,
    String? assignedStaffId,
    String? assignedStaffName,
    String? orderLineUuid,
    Map<String, dynamic>? serviceSettlement,
  }) {
    return TempProductSaleRecord(
      productRecordId:
          productRecordId ?? this.productRecordId,
      createdAt: createdAt ?? this.createdAt,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      shopId: shopId ?? this.shopId,
      staffId: staffId ?? this.staffId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      staffName: staffName ?? this.staffName,
      recepitId: recepitId ?? this.recepitId,
      discount: discount ?? this.discount,
      quantity: quantity ?? this.quantity,
      revenue: revenue ?? this.revenue,
      discountedAmount:
          discountedAmount ?? this.discountedAmount,
      originalCost: originalCost ?? this.originalCost,
      costPrice: costPrice ?? this.costPrice,
      customPriceSet: customPriceSet ?? this.customPriceSet,
      departmentName: departmentName ?? this.departmentName,
      departmentUuid: departmentUuid ?? this.departmentUuid,
      addToStock: addToStock ?? this.addToStock,
      uuid: uuid ?? this.uuid,
      productUuid: productUuid ?? this.productUuid,
      customerUuid: customerUuid ?? this.customerUuid,
      receiptUuid: receiptUuid ?? this.receiptUuid,
      invoiceUuid: invoiceUuid ?? this.invoiceUuid,
      fixedDiscount: fixedDiscount ?? this.fixedDiscount,
      isProductManaged:
          isProductManaged ?? this.isProductManaged,
      setTotalPrice: setTotalPrice ?? this.setTotalPrice,
      unit: unit ?? this.unit,
      useWholeSalePrice:
          useWholeSalePrice ?? this.useWholeSalePrice,
      useGroupQuantity:
          useGroupQuantity ?? this.useGroupQuantity,
      qttyPerGroup: qttyPerGroup ?? this.qttyPerGroup,
      isVoid: isVoid ?? this.isVoid,
      unitsList: unitsList ?? this.unitsList,
      unitUuid: unitUuid ?? this.unitUuid,
      pricesList: pricesList ?? this.pricesList,
      priceUuid: priceUuid ?? this.priceUuid,
      widthDimension: widthDimension ?? this.widthDimension,
      heightDimension:
          heightDimension ?? this.heightDimension,
      quantityType: quantityType ?? this.quantityType,
      manageSalesWastage:
          manageSalesWastage ?? this.manageSalesWastage,
      isPercentageWastage:
          isPercentageWastage ?? this.isPercentageWastage,
      wastageAmount: wastageAmount ?? this.wastageAmount,
      wastageUnitUuid:
          wastageUnitUuid ?? this.wastageUnitUuid,
      dimensionUnit: dimensionUnit ?? this.dimensionUnit,
      dimensionUnitConversion:
          dimensionUnitConversion ??
          this.dimensionUnitConversion,
      voidReason: voidReason ?? this.voidReason,
      serviceUuid: serviceUuid ?? this.serviceUuid,
      serviceStatus: serviceStatus ?? this.serviceStatus,
      scheduledStart: scheduledStart ?? this.scheduledStart,
      scheduledEnd: scheduledEnd ?? this.scheduledEnd,
      assignedStaffType:
          assignedStaffType ?? this.assignedStaffType,
      assignedStaffId:
          assignedStaffId ?? this.assignedStaffId,
      assignedStaffName:
          assignedStaffName ?? this.assignedStaffName,
      serviceSettlement:
          serviceSettlement ?? this.serviceSettlement,
      orderLineUuid: orderLineUuid ?? this.orderLineUuid,
    );
  }

  //
  //
  //
  //
  //

  List<ProductPricesClass> getPriceListFinal() {
    return getPricesList()
        .map((item) => item.copyWith())
        .toList();
  }

  ProductPricesClass getSelectedPrice({
    String? priceUuidNew,
  }) {
    final requestedPriceUuid = priceUuidNew ?? priceUuid;
    var items = getPricesList().where(
      (item) => item.uuid == requestedPriceUuid,
    );
    if (items.isEmpty) {
      return getPrimaryPrice();
    } else {
      return getPricesList().firstWhere(
        (item) => item.uuid == requestedPriceUuid,
      );
    }
  }

  ProductPricesClass getPrimaryPrice() {
    if (getPricesList().isEmpty == true ||
        getPricesList()
            .where((item) => item.isPrimary == true)
            .isEmpty) {
      return ProductPricesClass(
        uuid: uuidGen(),
        staffUuid: currentUser().userId,
        createdAt: DateTime.now(),
        staffName: currentUser().name,
        priceValue: revenue,
        name: 'Price',
        isPrimary: true,
        itemUuid: uuid!,
        priceType: 1,
      );
    } else {
      return getPricesList()
          .where((item) => item.isPrimary == true)
          .first;
    }
  }

  List<ProductPricesClass> getPricesList() {
    List<ProductPricesClass> tempList() {
      if (pricesList == null ||
          pricesList?.isEmpty == true) {
        List<ProductPricesClass> tempList = [
          ProductPricesClass(
            uuid: uuidGen(),
            staffUuid: currentUser().userId,
            createdAt: DateTime.now(),
            staffName: currentUser().name,
            priceValue: revenue,
            name: 'Price',
            isPrimary: true,
            itemUuid: uuid!,
            priceType: 1,
          ),
        ];
        return tempList;
      } else {
        return pricesList ?? [];
      }
    }

    if (tempList().length < 2) {
      return tempList();
    } else {
      return [
        tempList().firstWhere((item) => item.isPrimary),
        ...tempList().where((item) => !item.isPrimary),
      ];
    }
  }

  //
  //
  //
  //
  //
  //
  //

  List<ProductUnitsClass> getUnitListFinal() {
    return getUnitsList()
        .map((item) => item.copyWith())
        .toList();
  }

  double getSelectedUnitQuantity({BuildContext? context}) {
    if (unitsList == null || unitsList?.isEmpty == true) {
      return quantity;
    } else {
      var items = unitsList!.where(
        (item) => item.uuid == unitUuid,
      );
      if (items.isEmpty) {
        return quantity;
      } else {
        var item = items.first;
        if (quantityType == 2 &&
            item.dimensionType != null) {
          return quantity;
        }
        return item.getQuantityEquivDivided(
          index: 1,
          context: context,
          newQuantity: quantity,
        );
      }
    }
  }

  double getSelectedUnitQuantityMultiplied({
    BuildContext? context,
  }) {
    if (unitsList == null || unitsList?.isEmpty == true) {
      return quantity;
    } else {
      var items = unitsList!.where(
        (item) => item.uuid == unitUuid,
      );
      if (items.isEmpty) {
        return quantity;
      } else {
        var item = items.first;
        if (quantityType == 2 &&
            item.dimensionType != null) {
          return getActualQuantity();
        }
        return item.getQuantityEquivMultiplied(
          index: 1,
          newQuantity: quantity,
          context: context,
          customWidth: widthDimension,
          customHeight: heightDimension,
        );
      }
    }
  }

  ProductUnitsClass getSelectedUnit({String? unitUuidNew}) {
    final requestedUnitUuid = unitUuidNew ?? unitUuid;
    var items = getUnitsList().where(
      (item) => item.uuid == requestedUnitUuid,
    );
    if (items.isEmpty) {
      if (useGroupQuantity == true) {
        final groupUnits = getUnitsList().where(
          (item) => !item.isPrimary,
        );
        if (groupUnits.isNotEmpty) {
          return groupUnits.first;
        }
      }
      return getPrimaryUnit();
    } else {
      return getUnitsList().firstWhere(
        (item) => item.uuid == requestedUnitUuid,
      );
    }
  }

  ProductUnitsClass getPrimaryUnit() {
    if (getUnitsList().isEmpty == true ||
        getUnitsList()
            .where((item) => item.isPrimary == true)
            .isEmpty) {
      return ProductUnitsClass(
        uuid: uuidGen(),
        staffUuid: currentUser().userId,
        createdAt: DateTime.now(),
        staffName: currentUser().name,
        conversion: 1,
        name:
            unit == 'Others'
                ? 'Unit(s)'
                : unit ?? 'Unit(s)',
        isPrimary: true,
        productUuid: uuid!,
      );
    } else {
      return getUnitsList()
          .where((item) => item.isPrimary == true)
          .first;
    }
  }

  List<ProductUnitsClass> getUnitsList() {
    List<ProductUnitsClass> tempList() {
      if (unitsList == null || unitsList?.isEmpty == true) {
        List<ProductUnitsClass> tempList = [
          ProductUnitsClass(
            uuid: uuidGen(),
            staffUuid: currentUser().userId,
            createdAt: DateTime.now(),
            staffName: currentUser().name,
            conversion: 1,
            name:
                unit == 'Others'
                    ? 'Unit(s)'
                    : unit ?? 'Unit(s)',
            isPrimary: true,
            productUuid: uuid!,
          ),
        ];
        if (useGroupQuantity == true) {
          var newItem = ProductUnitsClass(
            uuid: uuidGen(),
            staffUuid: currentUser().userId,
            createdAt: DateTime.now(),
            staffName: currentUser().name,
            conversion: qttyPerGroup ?? 1,
            name: 'Group(s)',
            isPrimary: false,
            productUuid: uuid!,
          );
          tempList.add(newItem);
        }
        return tempList;
      } else {
        final tempList = List<ProductUnitsClass>.from(
          unitsList!,
        );
        if (useGroupQuantity == true &&
            tempList.every((item) => item.isPrimary)) {
          tempList.add(
            ProductUnitsClass(
              uuid: uuidGen(),
              staffUuid: currentUser().userId,
              createdAt: DateTime.now(),
              staffName: currentUser().name,
              conversion: qttyPerGroup ?? 1,
              name: 'Group(s)',
              isPrimary: false,
              productUuid: productUuid ?? '',
            ),
          );
        }
        return tempList;
      }
    }

    if (tempList().length < 2) {
      return tempList();
    } else {
      return [
        tempList().firstWhere((item) => item.isPrimary),
        ...tempList().where((item) => !item.isPrimary),
      ];
    }
  }

  double getActualQuantity() {
    final selectedUnit = getSelectedUnit();
    final conversion = selectedUnit.conversion;
    if (!conversion.isFinite || conversion <= 0) {
      throw StateError(
        'Unit conversion must be greater than zero to convert quantities.',
      );
    }
    if (quantityType == 2 && selectedUnit.isAreaUnit) {
      return quantity * conversion;
    }
    // Sheet units, and units without a dimension type, count
    // pieces of the line's size, as the cart does.
    if (quantityType == 2) {
      return quantity * conversion * dimensionArea();
    }
    return quantity * conversion;
  }

  // Wastage area this line took from stock. Only lines saved
  // with manageSalesWastage == true applied it; older lines
  // (null) never did, so they count as 0.
  double wastageArea() {
    if (quantityType != 2 || manageSalesWastage != true) {
      return 0;
    }
    return computeWastageArea(
      baseArea: getActualQuantity(),
      amount:
          isPercentageWastage == true ||
                  wastageAmount == null
              ? wastageAmount
              : wastageAmount! * wastageAreaPerUnit(),
      isPercentage: isPercentageWastage,
    );
  }

  // Area one unit of fixed wastage stands for, as the cart line
  // converts it (piece units at the line's size). 1 without a
  // stored unit: older lines kept the amount in area.
  double wastageAreaPerUnit() {
    final prim = getPrimaryUnit();
    final targetUuid = wastageUnitUuid ?? prim.uuid;
    final unit =
        getUnitsList()
            .where((unit) => unit.uuid == targetUuid)
            .firstOrNull ??
        prim;
    if (quantityType == 2 &&
        unit.dimensionType == ProductUnitsClass.areaUnit) {
      return unit.conversion > 0 ? unit.conversion : 1.0;
    }
    if (quantityType == 2) {
      final area =
          dimensionArea() > 0 ? dimensionArea() : 1.0;
      return (unit.conversion > 0 ? unit.conversion : 1.0) *
          area;
    }
    return unit.conversion > 0 ? unit.conversion : 1.0;
  }

  // Quantity this line took from stock, in base units (area for
  // 2D): the sale quantity + wastage. Delete restores this.
  double getStockQuantity() {
    return getActualQuantity() + wastageArea();
  }

  bool get hasDimensions =>
      (widthDimension != null && widthDimension! > 0) &&
      (heightDimension != null && heightDimension! > 0);

  bool get hasCustomDimensions =>
      (widthDimension != null && widthDimension! > 0) ||
      (heightDimension != null && heightDimension! > 0);

  // Total line quantity displayed in Cart Tile and Receipts.
  // When a 2D item has custom dimensions, this is the equivalent quantity
  // in the primary unit (e.g. 1.0 M²).
  // For all other lines, it is the line quantity in the selected unit.
  double displayQuantity({TempProductClass? product}) {
    if (quantityType == 2 && hasCustomDimensions) {
      return getStockQuantity();
    }
    return historyQuantityChange(product: product);
  }

  // Decimal fraction / unit quantity for ItemHistory (e.g. 0.5 Slabs).
  double historyQuantityChange({
    TempProductClass? product,
  }) {
    if (quantityType == 2) {
      final unit = getSelectedUnit();
      if (unit.dimensionType ==
          ProductUnitsClass.areaUnit) {
        return getStockQuantity() /
            (unit.conversion > 0 ? unit.conversion : 1.0);
      }
      final wholeArea =
          (product != null && product.dimensionArea() > 0)
              ? product.dimensionArea() *
                  (unit.conversion > 0
                      ? unit.conversion
                      : 1.0)
              : (unit.conversion > 0
                      ? unit.conversion
                      : 1.0) *
                  dimensionArea();
      if (wholeArea > 0) {
        return getStockQuantity() / wholeArea;
      }
    }
    final wastage = wastageArea();
    if (wastage <= 0) return quantity;
    final base = getActualQuantity();
    if (base <= 0) return quantity;
    return quantity + quantity * wastage / base;
  }

  // Unit name displayed in Cart Tile and Receipts.
  String displayUnitName() {
    if (quantityType == 2 && hasCustomDimensions) {
      final pUnit = getPrimaryUnit();
      return pUnit.name == 'Others'
          ? 'Unit(s)'
          : pUnit.name;
    }
    final sel = getSelectedUnit();
    return sel.name == 'Others' ? 'Unit(s)' : sel.name;
  }

  double baseQuantityInSaleUnit({
    TempProductClass? product,
  }) {
    if (quantityType == 2) {
      final unit = getSelectedUnit();
      if (unit.dimensionType ==
          ProductUnitsClass.areaUnit) {
        return getActualQuantity() /
            (unit.conversion > 0 ? unit.conversion : 1.0);
      }
      final wholeArea =
          (product != null && product.dimensionArea() > 0)
              ? product.dimensionArea() *
                  (unit.conversion > 0
                      ? unit.conversion
                      : 1.0)
              : (unit.conversion > 0
                      ? unit.conversion
                      : 1.0) *
                  dimensionArea();
      if (wholeArea > 0) {
        return getActualQuantity() / wholeArea;
      }
    }
    return quantity;
  }

  // Wastage calculated in the primary unit (e.g. 0.1 Slabs, or 2.0 M²).
  double wastageInPrimaryUnit({TempProductClass? product}) {
    final wArea = wastageArea();
    if (wArea <= 0) return 0;
    final primUnit =
        product?.getPrimaryUnit() ?? getPrimaryUnit();
    final productArea =
        (product != null && product.dimensionArea() > 0)
            ? product.dimensionArea()
            : dimensionArea();
    final areaPerUnit =
        primUnit.dimensionType == ProductUnitsClass.areaUnit
            ? (primUnit.conversion > 0
                ? primUnit.conversion
                : 1.0)
            : (primUnit.conversion > 0
                    ? primUnit.conversion
                    : 1.0) *
                (productArea > 0 ? productArea : 1.0);
    if (!areaPerUnit.isFinite || areaPerUnit <= 0) return 0;
    return wArea / areaPerUnit;
  }

  // Backward compatibility alias: wastage is now always in primary unit.
  double wastageInSaleUnit({TempProductClass? product}) =>
      wastageInPrimaryUnit(product: product);

  // "incl. 0.1 Slab wastage", or '' without wastage (always in primary unit).
  String wastageNote({TempProductClass? product}) {
    final wastage = wastageInPrimaryUnit(product: product);
    if (wastage <= 1e-9) return '';
    final primUnit =
        product?.getPrimaryUnit() ?? getPrimaryUnit();
    final unitName =
        primUnit.name == 'Others'
            ? 'Unit(s)'
            : primUnit.name;
    return 'incl. ${formatDimension(wastage)} $unitName wastage';
  }

  // Quantity text for item-history records.
  String historyQuantityText({TempProductClass? product}) {
    return formatDimension(
      historyQuantityChange(product: product),
    );
  }

  // Quantity text for receipts and cart display.
  String quantityText({TempProductClass? product}) {
    return formatDimension(
      displayQuantity(product: product),
    );
  }

  // Unit label for ItemHistory.
  // Shows selected unit, plus primary unit equiv in brackets if they differ:
  // e.g. "bottles (0.2 Crates)" or "Slabs (0.5 M²)", or just "Crates" / "M²".
  String historyUnit({TempProductClass? product}) {
    final selUnit = getSelectedUnit();
    final primUnit =
        product?.getPrimaryUnit() ?? getPrimaryUnit();
    final selName =
        selUnit.name == 'Others'
            ? 'Unit(s)'
            : selUnit.name.trim();
    final primName =
        primUnit.name == 'Others'
            ? 'Unit(s)'
            : primUnit.name.trim();

    if (selName.isEmpty) return primName;
    if (primName.isEmpty ||
        selName.toLowerCase() == primName.toLowerCase()) {
      return selName;
    }

    final primaryQty = primUnit.getQuantityEquivDivided(
      index: 1,
      newQuantity: getStockQuantity(),
      product: product,
    );

    return formatHistoryUnit(
      selectedUnit: selName,
      primaryUnit: primName,
      primaryQuantity: primaryQty,
    );
  }

  String historyWastageText({TempProductClass? product}) {
    final wastage = wastageInPrimaryUnit(product: product);
    if (wastage <= 1e-9) return '';
    final primUnit =
        product?.getPrimaryUnit() ?? getPrimaryUnit();
    final unitName =
        primUnit.name == 'Others'
            ? 'Unit(s)'
            : primUnit.name;
    return ' (incl. ${formatDimension(wastage)} $unitName wastage)';
  }

  // Custom totals don't change with wastage, so a "per 1" price
  // divides by the sale quantity; other lines by the quantity
  // with wastage. Sale unit and base unit versions.
  bool get _isCustomTotal =>
      customPriceSet && setTotalPrice == true;

  double priceQuantity() {
    return _isCustomTotal ? quantity : displayQuantity();
  }

  double priceBaseQuantity() {
    return _isCustomTotal
        ? getActualQuantity()
        : getStockQuantity();
  }

  // Width × height this line was sold at, converted to base unit area. 1 when not set.
  double dimensionArea() {
    if (widthDimension == null ||
        heightDimension == null ||
        widthDimension! * heightDimension! <= 0) {
      return 1;
    }
    final dConversion =
        (dimensionUnitConversion != null &&
                dimensionUnitConversion! > 0)
            ? dimensionUnitConversion!
            : 1.0;
    return (widthDimension! * heightDimension!) /
        dConversion;
  }

  String dimensionsLabel() {
    return formatDimensionsLabel(
      widthDimension,
      heightDimension,
      unit: dimensionUnit,
    );
  }
}
