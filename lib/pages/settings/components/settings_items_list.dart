import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/manage_payment_methods_dialog.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/constants/subscription/multiple_stores_auth.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/helpers/business_session_helper.dart';
// import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
// import 'package:stockall/pages/business_sessions/business_sessions_control_page.dart';
// import 'package:stockall/pages/business_sessions/business_sessions_settings_page.dart';
import 'package:stockall/pages/barcode_printing_page/barcode_printing_page.dart';
import 'package:stockall/pages/business_sessions/business_sessions_control_page.dart';
import 'package:stockall/pages/business_sessions/business_sessions_settings_page.dart';
import 'package:stockall/pages/categories/categories_page.dart';
import 'package:stockall/pages/custom_printing_page/custom_printing_page.dart';
import 'package:stockall/pages/departments/departments_dashboard.dart';
import 'package:stockall/pages/profile/profile_page.dart';
import 'package:stockall/pages/room_attendants/room_attendants_page.dart';
import 'package:stockall/pages/settings/components/clear_total_cache_widget.dart';
import 'package:stockall/pages/settings/components/view_app_logs_widget.dart';
import 'package:stockall/pages/settings/components/view_update_info.dart';
import 'package:stockall/pages/settings/components/manage_access_pin.dart';
import 'package:stockall/pages/settings/components/manage_service_charge.dart';
import 'package:stockall/pages/settings/components/manage_departments_toggle_switch.dart';
import 'package:stockall/pages/settings/components/manage_inventory_switch_toggle.dart';
import 'package:stockall/pages/settings/components/set_closing_time.dart';
import 'package:stockall/pages/settings/components/toggle_bulk_sale.dart';
import 'package:stockall/pages/settings/components/toggle_manage_hotel.dart';
import 'package:stockall/pages/settings/components/toggle_manage_productions.dart';
import 'package:stockall/pages/settings/components/toggle_manage_services.dart';
import 'package:stockall/pages/settings/components/toggle_print_continuous_docket.dart';
import 'package:stockall/pages/settings/components/toggle_print_sales_docket.dart';
import 'package:stockall/pages/settings/components/toggle_manage_online_cart.dart';
import 'package:stockall/pages/settings/components/toggle_track_cart.dart';
import 'package:stockall/pages/settings/components/toggle_use_item_images.dart';
import 'package:stockall/pages/settings/components/use_screen_keyboard.dart';
import 'package:stockall/pages/settings/settings_page.dart';
import 'package:stockall/pages/shop_setup/document_templates/edit_templates_page.dart';
import 'package:stockall/pages/shop_setup/shop_dashboard/shop_dashboard.dart';
import 'package:stockall/pages/shop_setup/shop_page/shop_page.dart';
import 'package:stockall/pages/sub_staffs/sub_staffs_page.dart';
import 'package:stockall/pages/subscription_page/subscription_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';

/// Shared settings items list rendered by both [SettingsPageDesktop] and
/// [SettingsPageMobile] so settings stay identical across all platforms.
class SettingsItemsList extends StatefulWidget {
  final TextEditingController passwordController;
  final TextEditingController productSearch;
  final TextEditingController discountPercentController;
  final ValueChanged<bool> onLoadingChanged;
  final ValueChanged<bool> onChangePlanLoadingChanged;
  final bool isDesktop;

  const SettingsItemsList({
    super.key,
    required this.passwordController,
    required this.productSearch,
    required this.discountPercentController,
    required this.onLoadingChanged,
    required this.onChangePlanLoadingChanged,
    this.isDesktop = false,
  });

  @override
  State<SettingsItemsList> createState() =>
      _SettingsItemsListState();
}

class _SettingsItemsListState
    extends State<SettingsItemsList> {
  Widget _settingsGroup({
    required dynamic theme,
    required String title,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: 4.0,
              bottom: 8.0,
            ),
            child: Text(
              title,
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade800,
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(
              vertical: 8,
              horizontal: 5,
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
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Material(
                color: Colors.transparent,
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _settingsGroup(
          theme: theme,
          title: 'Account & Store',
          children: [
            NavListTileDesktopAlt(
              title: 'Account',
              action: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) {
                      return ProfilePage();
                    },
                  ),
                );
              },
              height: 18,
              icon: Icons.person,
            ),
            Visibility(
              visible: authorization(
                authorized: Authorizations().manageShop,
              ),
              child: NavListTileDesktopAlt(
                height: 18,
                action: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) {
                        return ShopPage();
                      },
                    ),
                  );
                },
                title: 'Manage Shop',
                icon: Icons.home_filled,
              ),
            ),
            Visibility(
              visible: authorization(
                authorized:
                    Authorizations().manageShopDashboard,
              ),
              child: SubWrapper(
                isVisible:
                    !MultipleStoresAuthAction()
                        .manageShopDashboardAction(
                          context: context,
                        ),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () async {
                    bool isOnline =
                        ConnectivityProvider().isConnected;
                    if (isOnline) {
                      MultipleStoresAuthAction()
                          .manageShopDashboardAction(
                            // ignore: use_build_context_synchronously
                            context: context,
                            action: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) {
                                    return ShopDashboard();
                                  },
                                ),
                              );
                            },
                          );
                    } else {
                      showDialog(
                        // ignore: use_build_context_synchronously
                        context: context,
                        builder: (context) {
                          return InfoAlert(
                            theme: theme,
                            message:
                                'You need to turn on your internet connecting to access this page.',
                            title: 'Internet Required',
                          );
                        },
                      );
                    }
                  },
                  title: 'Stores Dashboard',
                  icon: Icons.space_dashboard_outlined,
                ),
              ),
            ),
            Visibility(
              visible: authorization(
                authorized:
                    Authorizations()
                        .setBusinessHeadquarters,
              ),
              child: NavListTileDesktopAlt(
                height: 18,
                action: () {
                  setStoreAsHeadquarters(context);
                },
                title: 'Set Business Head Quarter',
                icon: Icons.settings_suggest_outlined,
              ),
            ),
            Visibility(
              visible: authorization(
                authorized:
                    Authorizations().manageSubscription,
              ),
              child: NavListTileDesktopAlt(
                height: 18,
                action: () async {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) {
                        return SubscriptionPage();
                      },
                    ),
                  ).then((_) {
                    if (context.mounted) {
                      mainLocalLog('Context is mounted');
                      setState(() {});
                    } else {
                      mainLocalLog(
                        'Context is not mounted',
                      );
                    }
                  });
                },
                title: 'Manage Subscription',
                icon: Icons.workspace_premium_outlined,
              ),
            ),
          ],
        ),
        _settingsGroup(
          theme: theme,
          title: 'Access & Security',
          children: [
            NavListTileDesktopAlt(
              height: 18,
              action: () {
                manageAccessPinAction(context: context);
              },
              title:
                  authorization(
                        authorized:
                            Authorizations()
                                .generateAccessPin,
                      )
                      ? 'Manage Access Pin'
                      : 'View Access Pin',
              icon: Icons.key,
            ),
          ],
        ),
        _settingsGroup(
          theme: theme,
          title: 'Business Operations & Modules',
          children: [
            ManageInventoryToggleSwitch(),
            // UseGroupUnitToggle(),
            ToggleManageProductions(),
            ToggleManageServices(),
            ToggleManageHotel(),
            Visibility(
              visible:
                  authorization(
                    authorized:
                        Authorizations().viewRoomAttendants,
                  ) &&
                  (shop(context)?.manageHotel == true),
              child: NavListTileDesktopAlt(
                height: 18,
                action: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) =>
                              const RoomAttendantsPage(),
                    ),
                  );
                },
                title: 'Manage Room Attendants',
                icon: Icons.cleaning_services_outlined,
              ),
            ),
            // ToggleWholeSaleSwitch(),
            ManageDepartmentsToggleSwitch(),
            Visibility(
              visible:
                  authorization(
                    authorized:
                        Authorizations()
                            .manageDepartmentsDashboard,
                  ) &&
                  shop(context)?.manageDepartments == true,
              child: SubWrapper(
                isVisible:
                    !GeneralSettingsAuthAction()
                        .manageDeparmtmentsAction(
                          context: context,
                        ),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () {
                    GeneralSettingsAuthAction()
                        .manageDeparmtmentsAction(
                          context: context,
                          action: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) {
                                  return DepartmentsDashboard();
                                },
                              ),
                            );
                          },
                        );
                  },
                  title: 'View Departments',
                  icon: Icons.width_normal_outlined,
                ),
              ),
            ),
            Visibility(
              visible:
                  !authorization(
                    authorized:
                        Authorizations().viewAllDepartments,
                  ),
              child: SubWrapper(
                isVisible:
                    !GeneralSettingsAuthAction()
                        .manageDeparmtmentsAction(
                          context: context,
                        ),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () {
                    GeneralSettingsAuthAction().manageDeparmtmentsAction(
                      context: context,
                      action: () {
                        String? selectedDept;
                        setState(() {
                          selectedDept =
                              returnDepartmentProvider()
                                  .currentDepartment()
                                  ?.uuid;
                        });
                        showDialog(
                          context: context,
                          builder: (firstContext) {
                            return StatefulBuilder(
                              builder: (
                                secondContext,
                                setState,
                              ) {
                                return DialogTemplate(
                                  theme: theme,
                                  message:
                                      'Select Your Current Department',
                                  title:
                                      'Select Department',
                                  action: () {
                                    if (selectedDept !=
                                        null) {
                                      returnDepartmentProvider()
                                          .selectDepartment(
                                            departmentClass: returnDepartmentProvider()
                                                .departments
                                                .firstWhere(
                                                  (dept) =>
                                                      dept.uuid ==
                                                      selectedDept,
                                                ),
                                          );
                                      Navigator.of(
                                        context,
                                      ).pop();
                                    }
                                  },
                                  widget: SizedBox(
                                    height:
                                        screenHeight(
                                          context,
                                        ) -
                                        300,
                                    child: SingleChildScrollView(
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.symmetric(
                                              horizontal:
                                                  20.0,
                                              vertical: 15,
                                            ),
                                        child: Builder(
                                          builder: (
                                            context,
                                          ) {
                                            if (returnDepartmentProvider()
                                                .departments
                                                .isEmpty) {
                                              return SizedBox(
                                                height: 400,
                                                child: EmptyWidgetDisplayOnly(
                                                  title:
                                                      'No Department Found',
                                                  subText:
                                                      'You have not been added to any departments.',
                                                  theme:
                                                      theme,
                                                  height:
                                                      30,
                                                  altAction: () {
                                                    returnDepartmentProvider()
                                                        .getDepartments();
                                                  },
                                                  altActionText:
                                                      'Refresh',
                                                  icon:
                                                      Icons
                                                          .clear,
                                                ),
                                              );
                                            } else {
                                              return Column(
                                                spacing: 5,
                                                children:
                                                    returnDepartmentProvider()
                                                        .departments
                                                        .map(
                                                          (
                                                            dept,
                                                          ) => Material(
                                                            color:
                                                                Colors.transparent,
                                                            child: InkWell(
                                                              mouseCursor:
                                                                  SystemMouseCursors.click,
                                                              onTap: () {
                                                                if (returnDepartmentProvider().departments.length >
                                                                    1) {
                                                                  setState(
                                                                    () {
                                                                      selectedDept =
                                                                          dept.uuid;
                                                                    },
                                                                  );
                                                                }
                                                              },
                                                              child: Padding(
                                                                padding: const EdgeInsets.symmetric(
                                                                  vertical:
                                                                      9.0,
                                                                  horizontal:
                                                                      12,
                                                                ),
                                                                child: Row(
                                                                  mainAxisAlignment:
                                                                      MainAxisAlignment.spaceBetween,
                                                                  children: [
                                                                    Text(
                                                                      style: TextStyle(
                                                                        fontSize:
                                                                            theme.mobileTexts.b3.fontSize,
                                                                        fontWeight:
                                                                            FontWeight.bold,
                                                                      ),
                                                                      dept.name,
                                                                    ),
                                                                    Container(
                                                                      padding: EdgeInsets.all(
                                                                        2,
                                                                      ),
                                                                      decoration: BoxDecoration(
                                                                        shape:
                                                                            BoxShape.circle,
                                                                        border: Border.all(
                                                                          color:
                                                                              Colors.grey,
                                                                        ),
                                                                      ),
                                                                      child: Container(
                                                                        padding: EdgeInsets.all(
                                                                          5,
                                                                        ),
                                                                        decoration: BoxDecoration(
                                                                          shape:
                                                                              BoxShape.circle,
                                                                          color:
                                                                              selectedDept ==
                                                                                      dept.uuid
                                                                                  ? theme.lightModeColor.prColor250
                                                                                  : Colors.transparent,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        )
                                                        .toList(),
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                  title: 'Manage Departments',
                  icon: Icons.width_normal_outlined,
                ),
              ),
            ),
          ],
        ),
        _settingsGroup(
          theme: theme,
          title: 'Printing, Templates & Hardware',
          children: [
            NavListTileDesktopAlt(
              height: 18,
              action: () {
                showPrinterSettingsDialog(context);
              },
              title: 'Printer Settings',
              icon: Icons.print_outlined,
            ),
            TogglePrintSalesDocket(),
            TogglePrintContinuousDocket(),
            UseScreenKeyboard(),
            ToggleUseItemImages(),
          ],
        ),
        _settingsGroup(
          theme: theme,
          title: 'Sessions & Business Hours',
          children: [
            SetClosingTime(),
            Visibility(
              visible:
                  canUserManageBusinessSessionSettings(),
              child: NavListTileDesktopAlt(
                height: 18,
                action: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) =>
                              const BusinessSessionsSettingsPage(),
                    ),
                  );
                },
                title: 'Business Open & Close Settings',
                icon: Icons.schedule_rounded,
              ),
            ),
            Visibility(
              visible:
                  (returnShopProvider()
                          .userShop()
                          ?.isBusinessSessionsEnabled ==
                      true) &&
                  canUserOpenCloseBusiness(),
              child: NavListTileDesktopAlt(
                height: 18,
                action: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) =>
                              const BusinessSessionsControlPage(),
                    ),
                  );
                },
                title: 'Open / Close Business',
                icon: Icons.storefront_rounded,
              ),
            ),
          ],
        ),
        _settingsGroup(
          theme: theme,
          title: 'Sales, Cart & Pricing',
          children: [
            Visibility(
              visible: authorization(
                authorized:
                    Authorizations().managePaymentMethods,
              ),
              child: NavListTileDesktopAlt(
                height: 18,
                action: () {
                  showDialog(
                    context: context,
                    builder:
                        (context) =>
                            const ManagePaymentMethodsDialog(),
                  );
                },
                title: 'Payment Methods & Bank Accounts',
                icon: Icons.account_balance_outlined,
              ),
            ),
            ToggleTrackCart(),
            const ToggleManageOnlineCart(),
            const ManageServiceCharge(),
            Visibility(
              visible: authorization(
                authorized: Authorizations().updateProduct,
              ),

              child: SubWrapper(
                isVisible:
                    !ItemsAuthAction()
                        .applyVariationsAction(
                          context: context,
                        ),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () {
                    ItemsAuthAction().applyVariationsAction(
                      context: context,
                      action: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) {
                              return CategoriesPage();
                            },
                          ),
                        );
                      },
                    );
                  },
                  title: 'Manage Categories',
                  icon: Icons.category_outlined,
                ),
              ),
            ),
            Visibility(
              visible: authorization(
                authorized:
                    Authorizations().editReceiptTemplate,
              ),

              child: SubWrapper(
                isVisible:
                    !GeneralSettingsAuthAction()
                        .customizeReceiptTemplateAction(
                          context: context,
                        ),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () {
                    GeneralSettingsAuthAction()
                        .customizeReceiptTemplateAction(
                          context: context,
                          action: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) {
                                  return EditTemplatesPage();
                                },
                              ),
                            );
                          },
                        );
                  },
                  title: 'Edit Templates',
                  icon: Icons.description_outlined,
                ),
              ),
            ),
            ToggleBulkSale(),
            Visibility(
              visible:
                  shop(context)!.bulkSale == true &&
                  authorization(
                    authorized:
                        Authorizations().manageSubStaff,
                  ) &&
                  subPlans
                      .firstWhere(
                        (plan) =>
                            plan.plan ==
                            returnSubcsription(
                              context,
                            ).subscription?.plan,
                      )
                      .salesAuth
                      .bulkSale,
              child: NavListTileDesktopAlt(
                height: 18,
                action: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) {
                        return SubStaffsPage();
                      },
                    ),
                  );
                },
                title: 'Manage Sub Staffs',
                icon: Icons.people_outline_outlined,
              ),
            ),

            Visibility(
              visible: authorization(
                authorized:
                    Authorizations().generateBarcode,
              ),
              child: SubWrapper(
                isVisible:
                    !ItemsAuthAction()
                        .generateBarcodeAction(
                          context: context,
                        ),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () {
                    ItemsAuthAction().generateBarcodeAction(
                      context: context,
                      action: () {
                        if (kIsWeb) {
                          settingsGenerateProductBarcode(
                            context,
                            widget.productSearch,
                          );
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) {
                                return BarcodePrintingPage();
                              },
                            ),
                          );
                        }
                      },
                    );
                  },
                  title: 'Generate Product Barcode',
                  icon: Icons.qr_code_rounded,
                ),
              ),
            ),
            Visibility(
              visible: !kIsWeb,
              child: SubWrapper(
                isVisible:
                    !GeneralSettingsAuthAction()
                        .useCustomPrintsAction(
                          context: context,
                        ),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () {
                    GeneralSettingsAuthAction()
                        .useCustomPrintsAction(
                          context: context,
                          action: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) {
                                  return CustomPrintingPage();
                                },
                              ),
                            );
                          },
                        );
                  },
                  title: 'Custom Prints',
                  icon: Icons.print_outlined,
                ),
              ),
            ),
            Visibility(
              visible: authorization(
                authorized:
                    Authorizations().generalDiscount,
              ),
              child: SubWrapper(
                isVisible:
                    !SalesAuthAction().applyDiscountAction(
                      context: context,
                    ),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () {
                    SalesAuthAction().applyDiscountAction(
                      context: context,
                      action: () {
                        showDialog(
                          context: context,
                          builder: (confirmDialog) {
                            bool isDiscountLoading = false;
                            return StatefulBuilder(
                              builder: (context, setState) {
                                return DialogTemplate(
                                  showTopSection:
                                      returnShopProvider()
                                                      .userShop()!
                                                      .fixedDiscount ==
                                                  null &&
                                              returnShopProvider()
                                                      .userShop()!
                                                      .percentDiscount ==
                                                  null
                                          ? null
                                          : false,
                                  showBottomActionButtons:
                                      returnShopProvider()
                                                      .userShop()!
                                                      .fixedDiscount ==
                                                  null &&
                                              returnShopProvider()
                                                      .userShop()!
                                                      .percentDiscount ==
                                                  null
                                          ? null
                                          : false,
                                  theme: theme,
                                  message:
                                      'Set General Discount',
                                  title:
                                      'Set General Discount',
                                  action: () async {
                                    var fixedDiscount =
                                        returnShopProvider()
                                            .generalFixedDiscount;
                                    var percentDiscount =
                                        returnShopProvider()
                                            .generalPercentDiscount;
                                    if (!isDiscountLoading) {
                                      if (fixedDiscount ==
                                              null &&
                                          percentDiscount ==
                                              null &&
                                          widget
                                              .discountPercentController
                                              .text
                                              .isEmpty) {
                                        showDialog(
                                          context: context,
                                          builder: (
                                            context,
                                          ) {
                                            return InfoAlert(
                                              theme: theme,
                                              message:
                                                  'You have to select or enter a number in the text field before setting discount.',
                                              title:
                                                  'Empty Discount',
                                            );
                                          },
                                        );
                                      } else {
                                        showDialog(
                                          context: context,
                                          builder: (
                                            mainDialog,
                                          ) {
                                            return ConfirmationAlert(
                                              theme: theme,
                                              message:
                                                  'Are you sure you want to proceed to set general discount?',
                                              title:
                                                  'Proceed with action?',
                                              action: () async {
                                                Navigator.of(
                                                  mainDialog,
                                                ).pop();
                                                if (returnShopProvider()
                                                        .discountIndex ==
                                                    0) {
                                                  setState(() {
                                                    isDiscountLoading =
                                                        true;
                                                  });
                                                  await returnShopProvider().setPercentDiscount(
                                                    discount:
                                                        returnShopProvider().generalPercentDiscount ??
                                                        double.parse(
                                                          widget.discountPercentController.text,
                                                        ),
                                                  );
                                                  setState(() {
                                                    isDiscountLoading =
                                                        false;
                                                  });
                                                } else {
                                                  setState(() {
                                                    isDiscountLoading =
                                                        true;
                                                  });
                                                  await returnShopProvider().setFixedDiscount(
                                                    discount:
                                                        returnShopProvider().generalFixedDiscount ??
                                                        double.parse(
                                                          widget.discountPercentController.text,
                                                        ),
                                                  );
                                                  setState(() {
                                                    isDiscountLoading =
                                                        false;
                                                  });
                                                }
                                              },
                                            );
                                          },
                                        );
                                      }
                                    }
                                  },
                                  widget: Stack(
                                    alignment:
                                        AlignmentGeometry.xy(
                                          0,
                                          0,
                                        ),
                                    children: [
                                      Visibility(
                                        visible:
                                            returnShopProvider(
                                                  context:
                                                      context,
                                                ).userShop()?.fixedDiscount ==
                                                null &&
                                            returnShopProvider(
                                                  context:
                                                      context,
                                                ).userShop()?.percentDiscount ==
                                                null,
                                        child: Stack(
                                          children: [
                                            DiscountSetterBody(
                                              addListener:
                                                  () {},
                                              removeListener:
                                                  () {},
                                              isGeneral:
                                                  true,
                                              discountPercentController:
                                                  widget
                                                      .discountPercentController,
                                            ),
                                            Visibility(
                                              visible:
                                                  isDiscountLoading,
                                              child: ConstrainedBox(
                                                constraints:
                                                    BoxConstraints(
                                                      maxWidth:
                                                          500,
                                                    ),
                                                child: Container(
                                                  color:
                                                      const Color.fromARGB(
                                                        47,
                                                        255,
                                                        255,
                                                        255,
                                                      ),
                                                  height:
                                                      180,
                                                  width:
                                                      500,
                                                  child: Center(
                                                    child:
                                                        CircularProgressIndicator(),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Visibility(
                                        visible:
                                            returnShopProvider()
                                                    .userShop()
                                                    ?.fixedDiscount !=
                                                null ||
                                            returnShopProvider()
                                                    .userShop()
                                                    ?.percentDiscount !=
                                                null,
                                        child: ConstrainedBox(
                                          constraints:
                                              BoxConstraints(
                                                maxWidth:
                                                    500,
                                              ),
                                          child: Stack(
                                            alignment:
                                                AlignmentGeometry.xy(
                                                  0,
                                                  0,
                                                ),
                                            children: [
                                              Container(
                                                color:
                                                    const Color.fromARGB(
                                                      47,
                                                      255,
                                                      255,
                                                      255,
                                                    ),
                                                height: 250,
                                                width: 500,
                                                child: Center(
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    spacing:
                                                        10,
                                                    children: [
                                                      Text(
                                                        style: TextStyle(
                                                          fontSize:
                                                              theme.mobileTexts.b1.fontSize,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                        'Current Discount Applied',
                                                      ),
                                                      Container(
                                                        height:
                                                            3,
                                                        width:
                                                            200,
                                                        decoration: BoxDecoration(
                                                          borderRadius: BorderRadius.circular(
                                                            10,
                                                          ),
                                                          color:
                                                              theme.lightModeColor.secColor200,
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        height:
                                                            10,
                                                      ),
                                                      Row(
                                                        spacing:
                                                            10,
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        mainAxisAlignment:
                                                            MainAxisAlignment.center,
                                                        children: [
                                                          Icon(
                                                            size:
                                                                25,
                                                            color:
                                                                theme.lightModeColor.secColor200,
                                                            Icons.discount,
                                                          ),
                                                          Flexible(
                                                            child: Text(
                                                              style: TextStyle(
                                                                fontSize:
                                                                    theme.mobileTexts.h1.fontSize,
                                                                fontWeight:
                                                                    FontWeight.bold,
                                                              ),
                                                              "${returnShopProvider().userShop()!.fixedDiscount == null ? '%' : ''}${returnShopProvider().userShop()!.percentDiscount ?? formatMoneyMid(amount: returnShopProvider().userShop()!.fixedDiscount ?? 0, context: context)} ",
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      SizedBox(
                                                        height:
                                                            10,
                                                      ),
                                                      SizedBox(
                                                        width:
                                                            300,
                                                        child: MainButtonP(
                                                          themeProvider:
                                                              theme,
                                                          action: () async {
                                                            showDialog(
                                                              context:
                                                                  context,
                                                              builder: (
                                                                clearDiscountDialog,
                                                              ) {
                                                                return ConfirmationAlert(
                                                                  theme:
                                                                      theme,
                                                                  message:
                                                                      'Are you sure you want to clear your current applied discount?',
                                                                  title:
                                                                      'Clear Discount?',
                                                                  action: () async {
                                                                    setState(
                                                                      () {
                                                                        isDiscountLoading =
                                                                            true;
                                                                      },
                                                                    );
                                                                    Navigator.of(
                                                                      clearDiscountDialog,
                                                                    ).pop();
                                                                    await returnShopProvider().setPercentDiscount(
                                                                      discount:
                                                                          null,
                                                                    );
                                                                    setState(
                                                                      () {
                                                                        isDiscountLoading =
                                                                            false;
                                                                      },
                                                                    );
                                                                  },
                                                                );
                                                              },
                                                            );
                                                          },
                                                          text:
                                                              'Clear Discount',
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width:
                                                            300,
                                                        child: MainButtonTransparent(
                                                          themeProvider:
                                                              theme,
                                                          constraints:
                                                              BoxConstraints(),
                                                          text:
                                                              'Cancel',
                                                          action: () {
                                                            Navigator.of(
                                                              confirmDialog,
                                                            ).pop();
                                                          },
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              Visibility(
                                                visible:
                                                    isDiscountLoading,
                                                child: Container(
                                                  height:
                                                      200,
                                                  width:
                                                      300,
                                                  decoration: BoxDecoration(
                                                    color: const Color.fromARGB(
                                                      61,
                                                      255,
                                                      255,
                                                      255,
                                                    ),
                                                  ),
                                                  child: Center(
                                                    child:
                                                        CircularProgressIndicator(),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        ).then((_) {
                          returnShopProvider()
                              .clearDiscountsCache();
                          widget.discountPercentController
                              .clear();
                        });
                      },
                    );
                  },
                  title: 'Manage Discount',
                  icon: Icons.discount,
                ),
              ),
            ),
            Visibility(
              visible: authorization(
                authorized: Authorizations().manageVAT,
              ),
              child: SubWrapper(
                isVisible:
                    !GeneralSettingsAuthAction()
                        .manageVATAction(context: context),
                mainWidget: NavListTileDesktopAlt(
                  height: 18,
                  action: () {
                    GeneralSettingsAuthAction().manageVATAction(
                      context: context,
                      action: () {
                        var shopProvider =
                            returnShopProvider();
                        showDialog(
                          context: context,
                          builder: (context) {
                            return ConfirmationAlert(
                              theme: theme,
                              message:
                                  shopProvider
                                          .userShop()!
                                          .applyVAT!
                                      ? 'VAT of 7% will not be applied to your subsequent sales, are you sure you want to proceed?'
                                      : 'VAT of 7% will be added to your subsequent sales, are you sure you want to proceed?',
                              title:
                                  shopProvider
                                          .userShop()!
                                          .applyVAT!
                                      ? 'Remove VAT'
                                      : 'Apply VAT',
                              action: () async {
                                Navigator.of(context).pop();
                                shopProvider
                                    .toggleApplyVAT();
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                  endWidget: Builder(
                    builder: (context) {
                      if (returnShopProvider(
                        context: context,
                      ).isVatLoading) {
                        return SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            color:
                                theme
                                    .lightModeColor
                                    .secColor200,
                            strokeWidth: 2,
                          ),
                        );
                      } else {
                        return MyToggleButton(
                          isSmall: true,
                          boolValue:
                              returnShopProvider(
                                context: context,
                              ).userShop()?.applyVAT ??
                              true,
                          toggle: () {
                            GeneralSettingsAuthAction().manageVATAction(
                              context: context,
                              action: () {
                                var shopProvider =
                                    returnShopProvider();
                                showDialog(
                                  context: context,
                                  builder: (context) {
                                    return ConfirmationAlert(
                                      theme: theme,
                                      message:
                                          shopProvider
                                                  .userShop()!
                                                  .applyVAT!
                                              ? 'VAT of 7% will not be applied to your subsequent sales, are you sure you want to proceed?'
                                              : 'VAT of 7% will be added to your subsequent sales, are you sure you want to proceed?',
                                      title:
                                          shopProvider
                                                  .userShop()!
                                                  .applyVAT!
                                              ? 'Remove VAT'
                                              : 'Apply VAT',
                                      action: () async {
                                        Navigator.of(
                                          context,
                                        ).pop();
                                        shopProvider
                                            .toggleApplyVAT();
                                      },
                                    );
                                  },
                                );
                              },
                            );
                          },
                          theme: theme,
                        );
                      }
                    },
                  ),
                  title: 'Manage VAT ( $vat )',
                  icon: Icons.percent,
                ),
              ),
            ),
            //

            // NavListTileDesktopAlt(
            //   height: 18,
            //   action: () {
            //     Navigator.push(
            //       context,
            //       MaterialPageRoute(
            //         builder: (context) {
            //           return WaybillList();
            //         },
            //       ),
            //     );
            //   },
            //   title: 'Waybill',
            //   icon:
            //       Icons
            //           .earbuds_battery_outlined,
            // ),
          ],
        ),
        _settingsGroup(
          theme: theme,
          title: 'Support, App & Maintenance',
          children: [
            NavListTileDesktopAlt(
              height: 18,
              action: () async {
                showDialog(
                  context: context,
                  builder: (context) {
                    return ConfirmationAlert(
                      theme: theme,
                      message:
                          'You are about to download and install our official Native application, for better experience.',
                      title:
                          screenWidth(context) >
                                  tabletScreenSmall
                              ? 'Proceed to Download Desktop App'
                              : 'Proceed to Download Mobile App',
                      action: () async {
                        Navigator.of(context).pop();
                        await downloadApkFromApp(
                          context: context,
                        );
                      },
                    );
                  },
                );
              },
              title: 'Download Desktop App',
              icon: Icons.download_outlined,
            ),
            Visibility(
              visible: authorization(
                authorized:
                    Authorizations().contactStockall,
              ),
              child: NavListTileDesktopAlt(
                height: 18,
                action: () async {
                  phoneCall();
                },
                title:
                    'Call Us (${getContactPhoneNumber(formatIndex: 3)})',
                icon: Icons.phone,
              ),
            ),
            Visibility(
              visible: authorization(
                authorized:
                    Authorizations().contactStockall,
              ),
              child: NavListTileDesktopAlt(
                height: 14,
                action: () async {
                  openWhatsApp();
                },
                title: 'Chat With Us',
                svg: whatsappIconSvg,
              ),
            ),
            NavListTileDesktopAlt(
              height: 20,
              action: () async {
                await launchUrlMain(
                  "https://stockallsolution.com/help-center",
                );
              },
              title: 'Visit Help Center',
              icon: Icons.people_alt_outlined,
            ),
            NavListTileDesktopAlt(
              height: 18,
              action: () async {
                await launchUrlMain(
                  "https://stockallsolution.com/privacy-policy",
                );
              },
              title: 'Privacy P. & Terms/C.',
              icon: Icons.menu_book_rounded,
            ),
            NavListTileDesktopAlt(
              height: 18,
              action: () async {
                await launchUrlMain(
                  "https://stockallsolution.com",
                );
              },
              title: 'Go to Website.',
              icon: Icons.language_rounded,
            ),
            const ViewUpdateInfoWidget(),
            const ViewAppLogsWidget(),
            ClearTotalCacheWidget(),
          ],
        ),
      ],
    );
  }
}
