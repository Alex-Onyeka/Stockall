import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_room_categories/room_category_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/item_department.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/providers/theme_provider.dart';

// List and create / rename / delete dialogs shared by the mobile and
// desktop Room Categories pages. Room categories are separate from item
// categories; like item categories, a new one belongs to the current
// department.
mixin RoomCategoriesState<T extends StatefulWidget> on State<T> {
  bool isRefreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refreshCategories();
    });
  }

  Future<void> refreshCategories() async {
    if (isRefreshing || !mounted) return;
    setState(() => isRefreshing = true);
    try {
      await returnRoomCategoriesProvider().getCategories();
    } finally {
      if (mounted) setState(() => isRefreshing = false);
    }
  }

  Widget addCategoryButton(ThemeProvider theme) {
    return Padding(
      padding: const EdgeInsets.only(right: 6.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (authorization(
            authorized: Authorizations().createRoomCategories,
          ))
            TextButton.icon(
              onPressed: () => _editDialog(theme),
              icon: const Icon(Icons.add, size: 18),
              label: Text(
                'Add',
                style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              ),
            ),
          IconButton(
            tooltip: 'Refresh',
            mouseCursor: SystemMouseCursors.click,
            onPressed: isRefreshing ? null : refreshCategories,
            icon:
                isRefreshing
                    ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.lightModeColor.prColor300,
                      ),
                    )
                    : const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget categoriesBody(ThemeProvider theme) {
    final categories =
        returnRoomCategoriesProvider(context: context).categories();
    if (categories.isEmpty) {
      return EmptyWidgetDisplayOnly(
        title: 'No Room Categories Yet',
        subText:
            'Group rooms by floor, wing or type, e.g. Top Floor or Left Wing.',
        theme: theme,
        height: 25,
        icon: Icons.category_outlined,
        altAction: () => returnRoomCategoriesProvider().getCategories(),
        altActionText: 'Refresh',
        altIcon: Icons.refresh,
      );
    }
    return RefreshIndicator(
      onRefresh: () => returnRoomCategoriesProvider().getCategories(),
      backgroundColor: Colors.white,
      color: theme.lightModeColor.secColor200,
      child: ListView.separated(
        itemCount: categories.length,
        separatorBuilder:
            (_, __) => Divider(height: 1, color: Colors.grey.shade300),
        itemBuilder: (context, index) {
          final category = categories[index];
          final roomCount =
              returnRoomsProvider()
                  .roomsMain
                  .where(
                    (r) => r.categories?.contains(category.uuid) ?? false,
                  )
                  .length;
          return ListTile(
            title: Text(
              category.name,
              style: TextStyle(
                fontSize: theme.mobileTexts.b2.fontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '$roomCount room${roomCount == 1 ? '' : 's'}',
              style: TextStyle(fontSize: theme.mobileTexts.b4.fontSize),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (authorization(
                  authorized: Authorizations().updateRoomCategories,
                ))
                  IconButton(
                    tooltip: 'Rename',
                    mouseCursor: SystemMouseCursors.click,
                    onPressed: () => _editDialog(theme, category: category),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                if (authorization(
                  authorized: Authorizations().deleteRoomCategories,
                ))
                  IconButton(
                    tooltip: 'Delete',
                    mouseCursor: SystemMouseCursors.click,
                    onPressed: () => _confirmDelete(theme, category, roomCount),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: Colors.red.shade600,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _info(ThemeProvider theme, String title, String message) {
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(theme: theme, title: title, message: message),
    );
  }

  // Create (category == null) or rename.
  void _editDialog(ThemeProvider theme, {RoomCategoryClass? category}) {
    final controller = TextEditingController(text: category?.name ?? '');
    showDialog(
      context: context,
      builder: (dialogContext) {
        return DialogTemplate(
          theme: theme,
          title: category == null ? 'Add Room Category' : 'Rename Category',
          message: 'Enter the category name.',
          actionButtonText: 'Save',
          topRightWidget: IconButton(
            mouseCursor: SystemMouseCursors.click,
            onPressed: () => Navigator.of(dialogContext).pop(),
            icon: const Icon(Icons.clear, size: 20),
          ),
          action: () async {
            final name = controller.text.trim();
            if (name.isEmpty) {
              _info(
                theme,
                'Category Name Empty',
                'Category name cannot be empty. Please enter a name and try again.',
              );
              return;
            }
            final taken = returnRoomCategoriesProvider().categoriesMain.any(
              (c) =>
                  c.uuid != category?.uuid &&
                  c.name.toLowerCase() == name.toLowerCase(),
            );
            if (taken) {
              _info(
                theme,
                'Category Already Exists',
                'A room category named "$name" already exists.',
              );
              return;
            }
            final ok = await confirmHotelAction(
              context: dialogContext,
              theme: theme,
              title: category == null ? 'Add Category?' : 'Rename Category?',
              message:
                  category == null
                      ? 'Are you sure you want to add this category?'
                      : 'Are you sure you want to rename this category to "$name"?',
            );
            if (!ok || !dialogContext.mounted) return;
            Navigator.of(dialogContext).pop();
            final provider = returnRoomCategoriesProvider();
            final int res;
            if (category == null) {
              final department = ItemDepartment.current();
              res = await provider.createCategory(
                RoomCategoryClass(
                  uuid: uuidGen(),
                  shopId: shopId(),
                  name: name,
                  createdAt: DateTime.now(),
                  departmentId: department.uuid,
                  departmentName: department.name,
                ),
              );
            } else {
              category.name = name;
              res = await provider.updateCategory(category);
            }
            if (res == 0 && mounted) {
              _info(
                theme,
                'An Error Occurred',
                'The category could not be saved. Please try again.',
              );
            }
          },
          widget: Padding(
            padding: const EdgeInsets.only(top: 15.0),
            child: GeneralTextField(
              title: 'Category Name',
              hint: 'e.g. Top Floor',
              controller: controller,
              lines: 1,
              theme: theme,
              autoFocus: true,
            ),
          ),
        );
      },
    );
  }

  void _confirmDelete(
    ThemeProvider theme,
    RoomCategoryClass category,
    int roomCount,
  ) {
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Delete Category',
          message:
              roomCount == 0
                  ? 'You are about to delete "${category.name}". Are you sure you want to proceed?'
                  : 'You are about to delete "${category.name}". Its $roomCount room${roomCount == 1 ? '' : 's'} will not be deleted, only removed from this category. Are you sure you want to proceed?',
          action: () async {
            Navigator.of(confirmContext).pop();
            final res = await returnRoomCategoriesProvider().deleteCategory(
              category,
            );
            if (res == 0 && mounted) {
              _info(
                theme,
                'An Error Occurred',
                'The category could not be deleted. Please try again.',
              );
            }
          },
        );
      },
    );
  }
}
