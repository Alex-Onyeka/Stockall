import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_category_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Manage Service Categories (mirrors RoomCategoriesPage).
class ServiceCategoriesPage extends StatefulWidget {
  const ServiceCategoriesPage({super.key});

  @override
  State<ServiceCategoriesPage> createState() => _ServiceCategoriesPageState();
}

class _ServiceCategoriesPageState extends State<ServiceCategoriesPage> {
  Future<void> _showCategoryDialog(
    ThemeProvider theme, {
    ServiceCategoryClass? editing,
  }) async {
    final controller = TextEditingController(text: editing?.name ?? '');
    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return DialogTemplate(
          theme: theme,
          title:
              editing == null
                  ? 'Add Service Category'
                  : 'Edit Service Category',
          message:
              editing == null
                  ? 'Create a category to organize your services.'
                  : 'Rename this service category.',
          actionButtonText: editing == null ? 'Create' : 'Save',
          cancelText: 'Cancel',
          cancelAction: () => Navigator.of(dialogCtx).pop(),
          action: () async {
            final name = controller.text.trim();
            if (name.isEmpty) return;
            Navigator.of(dialogCtx).pop();
            final provider = returnServiceCategoriesProvider();
            if (editing == null) {
              final dept = returnDepartmentProvider().currentDepartment();
              await provider.createCategory(
                ServiceCategoryClass(
                  uuid: uuidGen(),
                  shopId: shopId(),
                  name: name,
                  departmentId: dept?.uuid,
                  departmentName: dept?.name,
                  createdAt: DateTime.now(),
                  updatedAt: DateTime.now(),
                ),
              );
            } else {
              editing.name = name;
              await provider.updateCategory(editing);
            }
          },
          widget: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Category Name',
              hintText: 'e.g. Hair Care, Repairs, Spa',
              border: OutlineInputBorder(),
            ),
          ),
        );
      },
    );
    controller.dispose();
  }

  Future<void> _deleteCategory(
    ThemeProvider theme,
    ServiceCategoryClass cat,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => ConfirmationAlert(
            theme: theme,
            title: 'Delete Service Category?',
            message:
                'Are you sure you want to delete "${cat.name}"? Services in this category will remain intact.',
            actionButtonText: 'Delete',
            action: () => Navigator.of(ctx).pop(true),
          ),
    );
    if (ok == true && mounted) {
      await returnServiceCategoriesProvider().deleteCategory(cat);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final categories =
        returnServiceCategoriesProvider(context: context).categories();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: appBar(
        context: context,
        title: 'Service Categories',
        widget: IconButton(
          tooltip: 'Add Category',
          onPressed: () => _showCategoryDialog(theme),
          icon: const Icon(Icons.add),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Expanded(
                child:
                    categories.isEmpty
                        ? EmptyWidgetDisplayOnly(
                          title: 'No Service Categories',
                          subText:
                              'Create categories to group and filter your services.',
                          icon: Icons.category_outlined,
                          theme: theme,
                          height: 35,
                        )
                        : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: categories.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 8),
                          itemBuilder: (ctx, i) {
                            final cat = categories[i];
                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.grey.shade200,
                                ),
                              ),
                              child: ListTile(
                                leading: Icon(
                                  Icons.label_outline_rounded,
                                  color: theme.lightModeColor.prColor300,
                                ),
                                title: Text(
                                  cat.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit',
                                      onPressed:
                                          () => _showCategoryDialog(
                                            theme,
                                            editing: cat,
                                          ),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 20,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete',
                                      onPressed:
                                          () => _deleteCategory(theme, cat),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 20,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: MainButtonP(
                  themeProvider: theme,
                  text: 'Add Service Category',
                  action: () => _showCategoryDialog(theme),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reusable multi-select Service Categories picker sheet/dialog with inline
/// "Create Category" option (used on Add Service page).
Future<List<String>?> showServiceCategoriesPicker({
  required BuildContext context,
  required List<String> initialSelected,
}) async {
  final theme = returnTheme(context, listen: false);
  final selected = Set<String>.from(initialSelected);
  final newCatController = TextEditingController();

  final result = await showDialog<List<String>>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final provider = returnServiceCategoriesProvider(context: ctx);
          final categories = provider.categories();

          Future<void> quickAdd() async {
            final name = newCatController.text.trim();
            if (name.isEmpty) return;
            final dept = returnDepartmentProvider().currentDepartment();
            final cat = ServiceCategoryClass(
              uuid: uuidGen(),
              shopId: shopId(),
              name: name,
              departmentId: dept?.uuid,
              departmentName: dept?.name,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            );
            await provider.createCategory(cat);
            newCatController.clear();
            setDialogState(() {
              selected.add(cat.uuid);
            });
          }

          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440, maxHeight: 540),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Select Service Categories',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.h4.fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: newCatController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: 'New category name...',
                              border: OutlineInputBorder(),
                            ),
                            onSubmitted: (_) => quickAdd(),
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.lightModeColor.prColor300,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: quickAdd,
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child:
                          categories.isEmpty
                              ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 24,
                                ),
                                child: Text(
                                  'No service categories yet. Add one above.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: theme.mobileTexts.b3.fontSize,
                                  ),
                                ),
                              )
                              : ListView.builder(
                                shrinkWrap: true,
                                itemCount: categories.length,
                                itemBuilder: (_, i) {
                                  final cat = categories[i];
                                  final checked = selected.contains(cat.uuid);
                                  return CheckboxListTile(
                                    dense: true,
                                    value: checked,
                                    activeColor: theme.lightModeColor.prColor300,
                                    title: Text(cat.name),
                                    onChanged: (v) {
                                      setDialogState(() {
                                        if (v == true) {
                                          selected.add(cat.uuid);
                                        } else {
                                          selected.remove(cat.uuid);
                                        }
                                      });
                                    },
                                  );
                                },
                              ),
                    ),
                    const SizedBox(height: 12),
                    MainButtonP(
                      themeProvider: theme,
                      text: 'Done (${selected.length} selected)',
                      action:
                          () => Navigator.of(dialogCtx).pop(selected.toList()),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
  newCatController.dispose();
  return result;
}
