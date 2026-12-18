import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/pin_code_widget/my_pin_code_widget.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/main.dart';

/// PIN requirement level for a cart operation when Manage Cart Operations is on.
enum CartPinRequirement {
  none('none', 'None'),
  activeStaff('active_staff', 'Active Staff PIN'),
  admin('admin', 'Admin PIN');

  final String key;
  final String label;
  const CartPinRequirement(this.key, this.label);

  static CartPinRequirement? fromKey(String? raw) {
    if (raw == null) return null;
    for (final v in values) {
      if (v.key == raw) return v;
    }
    return null;
  }
}

/// Every cart operation controlled by Manage Cart Operations -> Cart PIN Management.
enum CartPinActivity {
  deductItemQuantity(
    key: 'deduct_item_qty',
    label: 'Enter PIN When Deducting Item Quantity from Cart',
    defaultRequirement: CartPinRequirement.activeStaff,
  ),
  deleteItem(
    key: 'delete_item',
    label: 'Enter PIN When Deleting Item from Cart',
    defaultRequirement: CartPinRequirement.activeStaff,
  ),
  clearCart(
    key: 'clear_cart',
    label: 'Enter PIN When Clearing Cart',
    defaultRequirement: CartPinRequirement.admin,
  ),
  deleteCart(
    key: 'delete_cart',
    label: 'Enter PIN When Deleting Cart',
    defaultRequirement: CartPinRequirement.admin,
  ),
  renameCart(
    key: 'rename_cart',
    label: 'Enter PIN When Renaming Cart',
    defaultRequirement: CartPinRequirement.activeStaff,
  ),
  deleteSalesTerminal(
    key: 'delete_sales_terminal',
    label: 'Enter PIN When Deleting Sales Terminal',
    defaultRequirement: CartPinRequirement.admin,
    bulkSaleOnly: true,
  ),
  removeSubStaffFromTerminal(
    key: 'remove_sub_staff_from_terminal',
    label: 'Enter PIN When Removing Sub Staff from Sales Terminal',
    defaultRequirement: CartPinRequirement.activeStaff,
    bulkSaleOnly: true,
  ),
  addSubStaffToTerminal(
    key: 'add_sub_staff_to_terminal',
    label: 'Enter PIN When Adding Sub Staff to Sales Terminal',
    defaultRequirement: CartPinRequirement.activeStaff,
    bulkSaleOnly: true,
  );

  final String key;
  final String label;
  final CartPinRequirement defaultRequirement;
  final bool bulkSaleOnly;

  const CartPinActivity({
    required this.key,
    required this.label,
    required this.defaultRequirement,
    this.bulkSaleOnly = false,
  });
}

/// Activities shown in the Cart PIN Management section for [shop].
List<CartPinActivity> visibleCartPinActivities(TempShopClass? shop) {
  final bulkSaleOn = shop?.bulkSale == true;
  return CartPinActivity.values
      .where((a) => !a.bulkSaleOnly || bulkSaleOn)
      .toList();
}

/// Returns the configured PIN requirement for [activity] on [shop], ignoring
/// whether [TempShopClass.trackCart] is currently enabled (for the settings UI).
CartPinRequirement configuredCartPinRequirement(
  TempShopClass? shop,
  CartPinActivity activity,
) {
  return CartPinRequirement.fromKey(shop?.cartPinRules?[activity.key]) ??
      activity.defaultRequirement;
}

/// Returns the effective PIN requirement for [activity] on [shop].
/// Always returns [CartPinRequirement.none] when Manage Cart Operations is off.
CartPinRequirement effectiveCartPinRequirement(
  TempShopClass? shop,
  CartPinActivity activity,
) {
  if (shop?.trackCart != true) return CartPinRequirement.none;
  return configuredCartPinRequirement(shop, activity);
}

/// Builds a complete serialized map of all [CartPinActivity] rules from [rules].
Map<String, String> serializeCartPinRules(
  Map<CartPinActivity, CartPinRequirement> rules,
) {
  return {
    for (final activity in CartPinActivity.values)
      activity.key: (rules[activity] ?? activity.defaultRequirement).key,
  };
}

/// Prompts for the required PIN (if any) for [activity].
/// Returns `true` immediately when the requirement is [CartPinRequirement.none].
Future<bool> verifyCartPinAction({
  required BuildContext context,
  required CartPinActivity activity,
}) async {
  final requirement = effectiveCartPinRequirement(
    returnShopProvider().userShop(),
    activity,
  );
  if (requirement == CartPinRequirement.none) return true;
  return pinCodeAction(
    context: context,
    isMain: requirement == CartPinRequirement.admin,
  );
}

/// Shows an optional comment dialog (without PIN) used when Manage Cart
/// Operations is enabled but the action's PIN rule is [CartPinRequirement.none].
Future<({bool verified, String? comment})> showOptionalCartCommentDialog({
  required BuildContext context,
}) async {
  final res = await showDialog<({bool verified, String? comment})>(
    context: context,
    builder: (_) => const _OptionalCartCommentDialog(),
  );
  return res ?? (verified: false, comment: null);
}

class _OptionalCartCommentDialog extends StatefulWidget {
  const _OptionalCartCommentDialog();

  @override
  State<_OptionalCartCommentDialog> createState() =>
      _OptionalCartCommentDialogState();
}

class _OptionalCartCommentDialogState
    extends State<_OptionalCartCommentDialog> {
  final TextEditingController _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context, listen: false);
    return DialogTemplate(
      theme: theme,
      title: 'Add Comment',
      message: 'Enter an optional comment for this cart action.',
      actionButtonText: 'Proceed',
      action: () {
        final trimmed = _commentController.text.trim();
        Navigator.of(context).pop((
          verified: true,
          comment: trimmed.isEmpty ? null : trimmed,
        ));
      },
      widget: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: GeneralTextField(
          title: 'Comment',
          hint: 'Enter Comment (Optional)',
          controller: _commentController,
          lines: 2,
          minLines: 2,
          theme: theme,
          autoFocus: true,
        ),
      ),
    );
  }
}

/// Prompts for the required PIN with an optional comment field for [activity].
/// - When Manage Cart Operations is off: returns `(verified: true, comment: null)`.
/// - When Manage Cart Operations is on and the action's PIN rule is
///   [CartPinRequirement.none]: shows an optional comment-only dialog (no PIN)
///   when [showCommentField] is true, so void/deleted items still capture a
///   reason if provided.
/// - Otherwise: prompts for the configured PIN + optional comment.
Future<({bool verified, String? comment})> verifyCartPinActionWithComment({
  required BuildContext context,
  required CartPinActivity activity,
  bool showCommentField = true,
}) async {
  final shop = returnShopProvider().userShop();
  if (shop?.trackCart != true) {
    return (verified: true, comment: null);
  }
  final requirement = effectiveCartPinRequirement(shop, activity);
  if (requirement == CartPinRequirement.none) {
    if (!showCommentField) {
      return (verified: true, comment: null);
    }
    return showOptionalCartCommentDialog(context: context);
  }
  return pinCodeActionWithComment(
    context: context,
    isMain: requirement == CartPinRequirement.admin,
    showCommentField: showCommentField,
  );
}
