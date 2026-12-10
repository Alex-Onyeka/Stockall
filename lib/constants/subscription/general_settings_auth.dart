import 'package:flutter/material.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/subscription_provider.dart';

class GeneralSettingsAuth {
  final bool addSocials;
  final bool customizeReceiptTemplate;
  final bool allowOfflineUse;
  final bool manageVAT;
  final bool manageDepartments;
  final int numberOfDepartments;
  final bool useCloseSale;
  final bool useFloatingButton;
  final bool useOnScreenKeyboard;
  final bool trackCart;
  final bool manageProductions;
  final bool manageHotel;
  final bool manageServices;
  final bool manageCustomersAccountAndPoints;
  final bool useCustomPrints;
  final bool useItemImages;
  final int maxItemImages;
  final bool? manageOnlineCart;

  GeneralSettingsAuth({
    required this.addSocials,
    required this.customizeReceiptTemplate,
    required this.allowOfflineUse,
    required this.manageVAT,
    required this.manageDepartments,
    required this.numberOfDepartments,
    required this.useCloseSale,
    required this.useFloatingButton,
    required this.useOnScreenKeyboard,
    required this.trackCart,
    required this.manageProductions,
    required this.manageHotel,
    required this.manageServices,
    required this.manageCustomersAccountAndPoints,
    required this.useCustomPrints,
    required this.useItemImages,
    required this.maxItemImages,
    this.manageOnlineCart,
  });
}

class GeneralSettingsAuthAction {
  bool addSocialsAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .addSocials) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool useCloseSalesAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .useCloseSale) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool useCustomPrintsAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .useCustomPrints) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool trackCart({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .trackCart) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool manageCustomersAccountAndPoints({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .manageCustomersAccountAndPoints) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool manageProductions({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .manageProductions) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool manageHotel({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .manageHotel) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }

  bool manageServices({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .manageServices) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }

  bool useOnScreenKeyboardAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .useOnScreenKeyboard) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool useFloatingButtonAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .useFloatingButton) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
    // }
  }

  bool customizeReceiptTemplateAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .customizeReceiptTemplate) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }

  bool allowOfflineUseAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .allowOfflineUse) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }

  bool manageVATAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .manageVAT) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }

  bool manageDeparmtmentsAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .manageDepartments) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }

  bool numberOfDepartmentsAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    var currentNumberOfItems =
        returnDepartmentProvider().departments.length;
    if (subPlans
            .firstWhere((pl) => pl.plan == plan)
            .generalSettingsAuth
            .numberOfDepartments >
        currentNumberOfItems) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }

  bool useItemImagesAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .useItemImages) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }

  int maxItemImagesAllowed() {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) return 0;
    return subPlans
        .firstWhere((pl) => pl.plan == plan)
        .generalSettingsAuth
        .maxItemImages;
  }

  bool manageOnlineCartAction({
    required BuildContext? context,
    Function()? action,
  }) {
    var plan = SubscriptionProvider().subscription?.plan;
    if (plan == null) {
      return false;
    }
    if (subPlans
            .firstWhere((pl) => pl.plan == plan)
            .generalSettingsAuth
            .manageOnlineCart ==
        true) {
      action == null ? {} : action();
      return true;
    } else {
      if (action != null && context != null) {
        showUnauthorizedDialog(context);
      }
      return false;
    }
  }
}
