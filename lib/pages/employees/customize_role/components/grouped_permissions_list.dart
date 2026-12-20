import 'package:flutter/material.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

class GroupedPermissionsList extends StatelessWidget {
  final List<String> permissions;
  final List<String> selectedPermissions;
  final ValueChanged<String> onToggle;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  const GroupedPermissionsList({
    super.key,
    required this.permissions,
    required this.selectedPermissions,
    required this.onToggle,
    this.shrinkWrap = false,
    this.physics,
  });

  static List<({String title, Set<String> keys})>
  _groupSpecs() {
    final a = Authorizations();
    return [
      (
        title: 'Sales & Receipts',
        keys: {
          a.makeSale,
          a.viewSales,
          a.updateSale,
          a.deleteSale,
          a.makeRefund,
          a.editReceiptTemplate,
          a.setCustomReceiptCreatedDate,
          a.togglePrintSalesDocket,
          a.toggleBulkSale,
          a.manageSubStaff,
        },
      ),
      (
        title: 'Invoices',
        keys: {
          a.viewInvoices,
          a.updateInvoice,
          a.deleteInvoice,
        },
      ),
      (
        title: 'Orders',
        keys: {
          a.manageOrders,
          a.viewOrders,
          a.addOrders,
          a.updateOrders,
          a.deleteOrders,
        },
      ),
      (
        title: 'Cart & Payment Methods',
        keys: {
          a.toggleTrackCart,
          a.toggleManageOnlineCart,
          a.viewAllOnlineCarts,
          a.managePaymentMethods,
        },
      ),
      (
        title: 'Pricing, Discounts & Taxes',
        keys: {
          a.generalDiscount,
          a.salesDiscount,
          a.manageVAT,
          a.manageServiceCharge,
          a.selectMultiplePriceDuringSales,
          a.setCustomPriceDuringSales,
          a.sellBelowLowestSellingPrice,
          a.editSellingPrice,
          a.manageCostPrice,
        },
      ),
      (
        title: 'Items & Products',
        keys: {
          a.addProduct,
          a.updateProduct,
          a.deleteProduct,
          a.transferProduct,
          a.updateItemQuantity,
          a.viewItemQuantity,
          a.manageMultipleUnits,
          a.toggleUseGroupUnit,
          a.toggleUseItemImages,
          a.generateBarcode,
          a.viewItemsSummary,
          a.viewItemsHistory,
        },
      ),
      // Listed only when Services is on: see [groupRolePermissions].
      (title: 'Services', keys: servicesPermissions().toSet()),
      (
        title: 'Inventory & Storage',
        keys: {
          a.manageInventoryStorage,
          a.viewStorageItems,
          a.viewStorageFinance,
          a.switchStorageDepartment,
        },
      ),
      (
        title: 'Customers',
        keys: {
          a.viewCustomers,
          a.addCustomer,
          a.updateCustomer,
          a.deleteCustomer,
        },
      ),
      (
        title: 'Customer Accounts & Rewards',
        keys: {
          a.viewCustomersAccount,
          a.creditCustomersAccount,
          a.debitCustomersAccount,
          a.makeSalesFromCustomersAccount,
          a.deleteCustomersTransactions,
          a.toggleManageCustomersAccount,
          a.toggleManageCustomersReward,
          a.redeemCustomersReward,
        },
      ),
      (
        title: 'Suppliers',
        keys: {
          a.viewSuppliers,
          a.addSupplier,
          a.updateSupplier,
          a.deleteSupplier,
        },
      ),
      (title: 'Purchases', keys: {a.managePurchases}),
      (
        title: 'Expenses',
        keys: {
          a.viewExpenses,
          a.addExpense,
          a.updateExpenses,
          a.deleteExpenses,
        },
      ),
      (
        title: 'Production Items',
        keys: {
          a.toggleManageProductionItems,
          a.addProductionItems,
          a.updateProductionItems,
          a.deleteProductionItems,
          a.transferProductionItems,
          a.updateProductionItemQuantity,
          a.viewProductionItemQuantity,
        },
      ),
      (
        title: 'Production Materials',
        keys: {
          a.toggleManageProductionsStorage,
          a.manageProductionsStorage,
          a.addMaterials,
          a.updateMaterials,
          a.deleteMaterials,
          a.transferMaterials,
          a.updateMaterialQuantity,
          a.viewMaterialQuantity,
        },
      ),
      (
        title: 'Production & Usage Records',
        keys: {
          a.viewProductions,
          a.toggleManageProductions,
          a.addProductionRecords,
          a.updateProductionRecords,
          a.deleteProductionRecords,
          a.addMaterialsUsage,
          a.updateMaterialsUsage,
          a.deleteMaterialsUsage,
        },
      ),
      (
        title: 'Rooms & Categories',
        keys: {
          a.toggleManageHotel,
          a.viewRooms,
          a.viewAllRooms,
          a.createRooms,
          a.updateRooms,
          a.deleteRooms,
          a.manageRoomAvailability,
          a.updateRoomHousekeeping,
          a.createRoomCategories,
          a.updateRoomCategories,
          a.deleteRoomCategories,
          a.manageRoomSettings,
        },
      ),
      (
        title: 'Room Attendants',
        keys: {
          a.viewRoomAttendants,
          a.createRoomAttendants,
          a.updateRoomAttendants,
          a.deleteRoomAttendants,
          a.assignRoomAttendants,
        },
      ),
      (
        title: 'Bookings',
        keys: {
          a.viewBookings,
          a.viewAllBookings,
          a.createBookings,
          a.updateBookings,
          a.deleteBookings,
          a.checkInBookings,
          a.checkOutBookings,
          a.cancelBookings,
          a.applyBookingDiscount,
          a.manageEarlyBookingExtraHoursCost,
          a.manageBookingPayments,
          a.manageBookingExtraServices,
          a.manageBookingRoomServices,
          a.printBookingDetails,
          a.restrictRoomOrders,
        },
      ),
      (
        title: 'Reports & Analytics',
        keys: {
          a.viewReports,
          a.viewGeneralReport,
          a.viewItemsReport,
          a.viewStorageReport,
          a.viewReceiptSalesReport,
          a.viewInvoiceSalesReport,
          a.viewItemSalesReport,
          a.viewBusinessSessionsReport,
          a.viewServicesReport,
          a.viewProductionReport,
          a.viewOrderReport,
          a.viewPurchaseReport,
          a.viewSupplierReport,
          a.viewCustomerReport,
          a.viewStaffReport,
          a.viewExpensesReport,
          a.viewEventsLog,
          a.viewErrorLog,
          a.viewHotelReport,
          a.viewAllTransactionRecords,
          a.viewDate,
        },
      ),
      (
        title: 'Departments',
        keys: {
          a.toggleManageDepartments,
          a.viewAllDepartments,
          a.manageDepartmentsDashboard,
          a.createDepartments,
          a.updateDepartments,
          a.deleteDepartments,
          a.workOutsideDepartment,
        },
      ),
      (
        title: 'Business Sessions & Closing',
        keys: {
          a.manageBusinessSessionSettings,
          a.openCloseBusiness,
          a.setClosingSalesTime,
        },
      ),
      (
        title: 'Stores & Subscription',
        keys: {
          a.manageShop,
          a.createShop,
          a.viewAllShops,
          a.deleteShop,
          a.switchStores,
          a.manageShopDashboard,
          a.setBusinessHeadquarters,
          a.manageSubscription,
        },
      ),
      (
        title: 'Staff & Employees',
        keys: {
          a.employeePage,
          a.addEmployee,
          a.updateEmployee,
          a.deleteEmployee,
        },
      ),
      (
        title: 'Access & PIN Security',
        keys: {
          a.manageAccessPin,
          a.generateAccessPin,
          a.bypassPinRestriction,
        },
      ),
      (
        title: 'App, Notifications & Support',
        keys: {
          a.toggleOnScreenKeyboard,
          a.notificationsPage,
          a.deleteNotification,
          a.clearCache,
          a.contactStockall,
        },
      ),
    ];
  }

  List<({String title, List<String> items})>
  _buildGroups() {
    final specs = _groupSpecs();
    final assigned = <String>{};
    final groups = <({String title, List<String> items})>[];

    for (final spec in specs) {
      final matched =
          permissions
              .where((p) => spec.keys.contains(p))
              .toList()
            ..sort();
      if (matched.isNotEmpty) {
        assigned.addAll(matched);
        groups.add((title: spec.title, items: matched));
      }
    }

    final remaining =
        permissions
            .where((p) => !assigned.contains(p))
            .toList()
          ..sort();
    if (remaining.isNotEmpty) {
      groups.add((
        title: 'Other Permissions',
        items: remaining,
      ));
    }

    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final groups = _buildGroups();

    return ListView.builder(
      shrinkWrap: shrinkWrap,
      physics: physics,
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      itemCount: groups.length,
      itemBuilder: (context, idx) {
        final group = groups[idx];
        return Padding(
          padding: const EdgeInsets.only(bottom: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(
                  10,
                  20,
                  10,
                  15,
                ),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.grey.shade100,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: 0.045,
                      ),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 4.0,
                          bottom: 8.0,
                        ),
                        child: Text(
                          group.title.toUpperCase(),
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ),
                      Divider(height: 5, thickness: 0.5),
                      for (
                        int i = 0;
                        i < group.items.length;
                        i++
                      ) ...[
                        _permissionTile(
                          theme,
                          group.items[i],
                        ),
                        if (i < group.items.length - 1)
                          Divider(
                            height: 1,
                            thickness: 0.6,
                            color: Colors.grey.shade100,
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _permissionTile(dynamic theme, String permit) {
    final isSelected = selectedPermissions.contains(permit);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () => onToggle(permit),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 11.0,
            horizontal: 14.0,
          ),
          child: Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            spacing: 10,
            children: [
              Expanded(
                child: Text(
                  permit,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(1),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                    color:
                        isSelected
                            ? theme
                                .lightModeColor
                                .prColor250
                            : Colors.grey,
                  ),
                  color:
                      isSelected
                          ? theme.lightModeColor.prColor250
                          : Colors.transparent,
                ),
                child: Opacity(
                  opacity: isSelected ? 1 : 0,
                  child: const Icon(
                    size: 13,
                    color: Colors.white,
                    Icons.check,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The permissions the Customize Staff Role page lists: the general list,
/// then the Services group.
class RolePermissionGroups {
  final List<String> general;
  final List<String> services;

  const RolePermissionGroups({
    required this.general,
    required this.services,
  });
}

/// Splits the permissions for the Customize Staff Role page.
///
/// [catalogue] is the Owner role's access, the server's list of every
/// permission. The Services permissions come from the app
/// ([servicesPermissions]), so an Owner can grant them even before the
/// server's list has them. They are listed only when [servicesOn], under
/// their own heading, and never in the general list. "Work Outside
/// Department" is listed only when [departmentsOn] (Manage Departments).
/// [query] filters both lists, ignoring case.
RolePermissionGroups groupRolePermissions({
  required List<String> catalogue,
  required String query,
  required bool servicesOn,
  bool departmentsOn = false,
}) {
  final services = servicesPermissions();
  final workOutside = Authorizations().workOutsideDepartment;
  final q = query.trim().toLowerCase();
  bool matches(String p) => q.isEmpty || p.toLowerCase().contains(q);

  final general =
      catalogue
          .where(
            (p) =>
                !services.contains(p) &&
                (departmentsOn || p != workOutside) &&
                matches(p),
          )
          .toSet()
          .toList()
        ..sort();
  return RolePermissionGroups(
    general: general,
    services:
        servicesOn ? services.where(matches).toList() : const <String>[],
  );
}
