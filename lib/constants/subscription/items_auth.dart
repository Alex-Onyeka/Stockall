import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/subscription_provider.dart';

class ItemsAuth {
  final int numberOfItems;
  final bool useOfBarcode;
  final bool applyVariationToItems;
  final bool setexpiryDate;
  final bool allowStockallToManageInventory;
  final bool generateItemBarcode;
  final bool manageInventoryStorage;
  final bool useGroupUnit;
  final bool setWholeSale;
  final bool trackItemHistory;
  // Group Products: several items sold as one line.
  final bool groupProducts;

  ItemsAuth({
    required this.numberOfItems,
    required this.useOfBarcode,
    required this.applyVariationToItems,
    required this.setexpiryDate,
    required this.allowStockallToManageInventory,
    required this.generateItemBarcode,
    required this.manageInventoryStorage,
    required this.useGroupUnit,
    required this.setWholeSale,
    required this.trackItemHistory,
    required this.groupProducts,
  });
}

// Shown when a Group Product is created on a version older than
// the published one.
const String groupProductUpdateTitle = 'Update Stockall First';
const String groupProductUpdateMessage =
    'To create a Group Product, update Stockall on this device. Every device that sells the group needs the latest version, or its items will not leave stock.';

class ItemsAuthAction {
  /// Number of products the current plan still allows, or null when
  /// there is no active plan.
  int? itemsAllowedToAdd(BuildContext context) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) return null;
    final remaining =
        subPlans
            .firstWhere((pl) => pl.plan == plan)
            .itemsAuth
            .numberOfItems -
        returnData().productList().length;
    return remaining < 0 ? 0 : remaining;
  }

  bool numberOfItemsAction({
    required BuildContext context,
    Function()? action,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    // if (plan == 3) {
    //   action == null ? {} : action();
    //   return true;
    // } else {
    var currentNumberOfItems =
        returnData().productList().length;
    if (subPlans
            .firstWhere((pl) => pl.plan == plan)
            .itemsAuth
            .numberOfItems >
        currentNumberOfItems) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  // What stops a new Group Product from being created now, or
  // null: the plan must include Group Products, the item limit
  // (a group counts as an item) must not be reached, and the app
  // must not be older than the published version.
  GroupProductCreateBlock? groupProductCreateBlockNow(
    BuildContext context,
  ) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    final itemsAuth =
        plan == null
            ? null
            : subPlans
                .firstWhere((pl) => pl.plan == plan)
                .itemsAuth;
    return groupProductCreateBlock(
      hasPlan: itemsAuth != null,
      planHasGroupProducts: itemsAuth?.groupProducts ?? false,
      itemLimit: itemsAuth?.numberOfItems ?? 0,
      itemCount: returnData().productList().length,
      appNeedsUpdate: groupProductAppIsOlder(context),
    );
  }

  // True when this device's version is older than the published
  // one for its screen size. A build that is ahead, and a
  // published version that was never fetched, are not older.
  // (The "update available" prompt elsewhere asks only whether
  // the two differ; this does not change it.)
  bool groupProductAppIsOlder(BuildContext context) {
    final published =
        returnAppVersionProvider(
          context,
          listen: false,
        ).appVersion;
    final isMobile = screenWidth(context) <= mobileScreen;
    return appVersionIsOlder(
      running: isMobile ? appVersionMobile : appVersionDesktop,
      published:
          isMobile
              ? published?.mobileVersion
              : published?.desktopVersion,
    );
  }

  // True when a plan upgrade is what a new Group Product needs.
  bool groupProductNeedsUpgrade(BuildContext context) {
    final block = groupProductCreateBlockNow(context);
    return block ==
            GroupProductCreateBlock.planWithoutGroupProducts ||
        block == GroupProductCreateBlock.itemLimitReached;
  }

  // Runs [action] when a new Group Product can be created;
  // otherwise says what is needed.
  bool createGroupProductAction({
    required BuildContext context,
    required Function() action,
  }) {
    final block = groupProductCreateBlockNow(context);
    switch (block) {
      case null:
        action();
        return true;
      case GroupProductCreateBlock.noPlan:
        return false;
      case GroupProductCreateBlock.planWithoutGroupProducts:
      case GroupProductCreateBlock.itemLimitReached:
        showUnauthorizedDialog(context);
        return false;
      case GroupProductCreateBlock.appNeedsUpdate:
        showDialog(
          context: context,
          builder: (context) {
            return InfoAlert(
              theme: returnTheme(context, listen: false),
              title: groupProductUpdateTitle,
              message: groupProductUpdateMessage,
              icon: Icons.system_update_alt_rounded,
            );
          },
        );
        return false;
    }
  }

  bool manageInventoryStorageAction({
    required BuildContext context,
    Function()? action,
    Function()? failAction,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .manageInventoryStorage) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
        if (failAction != null) {
          failAction();
        }
      }
      return false;
    }
    // }
  }

  bool trackItemHistoryAction({
    required BuildContext? context,
    Function()? action,
    Function()? failAction,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .trackItemHistory) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        if (context != null) {
          showUnauthorizedDialog(context);
        }
        if (failAction != null) {
          failAction();
        }
      }
      return false;
    }
    // }
  }

  bool toggleSetWholeSaleAction({
    required BuildContext context,
    Function()? action,
    Function()? failAction,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .setWholeSale) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
        if (failAction != null) {
          failAction();
        }
      }
      return false;
    }
    // }
  }

  bool useGroupUnitAction({
    required BuildContext context,
    Function()? action,
    Function()? failAction,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    // if (plan == 3) {
    //   action == null ? {} : action();
    //   return true;
    // } else {
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .useGroupUnit) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
        if (failAction != null) {
          failAction();
        }
      }
      return false;
    }
    // }
  }

  bool useOfBArcodeAction({
    required BuildContext context,
    Function()? action,
    Function()? failAction,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    // if (plan == 3) {
    //   action == null ? {} : action();
    //   return true;
    // } else {
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .useOfBarcode) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
        if (failAction != null) {
          failAction();
        }
      }
      return false;
    }
    // }
  }

  bool applyVariationsAction({
    required BuildContext context,
    Function()? action,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    // if (plan == 3) {
    //   action == null ? {} : action();
    //   return true;
    // } else {
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .applyVariationToItems) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool setExpiryDateAction({
    required BuildContext context,
    Function()? action,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    // if (plan == 3) {
    //   action == null ? {} : action();
    //   return true;
    // } else {
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .setexpiryDate) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool allowStockallToManageItemAction({
    required BuildContext context,
    Function()? action,
    Function()? failAction,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    // if (plan == 3) {
    //   action == null ? {} : action();
    //   return true;
    // } else {
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .allowStockallToManageInventory) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
        if (failAction != null) {
          failAction();
        }
      }
      return false;
    }
    // }
  }

  bool generateBarcodeAction({
    required BuildContext context,
    Function()? action,
  }) {
    var plan =
        returnSubcsription(
          context,
          listen: false,
        ).subscription?.plan;
    if (plan == null) {
      return false;
    }
    // if (plan == 3) {
    //   action == null ? {} : action();
    //   return true;
    // } else {
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .itemsAuth
        .generateItemBarcode) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }
}
