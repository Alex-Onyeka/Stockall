import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_category_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';

/// Manage Service Categories (mirrors ExpenseCategoriesPage).
class ServiceCategoriesPage extends StatefulWidget {
  const ServiceCategoriesPage({super.key});

  @override
  State<ServiceCategoriesPage> createState() =>
      _ServiceCategoriesPageState();
}

class _ServiceCategoriesPageState
    extends State<ServiceCategoriesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        returnServiceCategoriesProvider().fetchCategories();
      }
    });
  }

  Future<void> _showCategoryDialog({
    ServiceCategoryClass? existing,
  }) async {
    await showDialog(
      context: context,
      builder: (_) => _ServiceCategoryDialog(existing: existing),
    );
  }

  void _confirmDelete(ServiceCategoryClass category) {
    final theme = returnTheme(context, listen: false);
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Delete Category?',
          message:
              'Delete "${category.name}"? Existing services under this category will remain intact.',
          action: () async {
            Navigator.of(dialogCtx).pop();
            await returnServiceCategoriesProvider()
                .deleteCategory(category);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final categories =
        returnServiceCategoriesProvider(
          context: context,
        ).categories();
    final isMobile =
        MediaQuery.of(context).size.width < mobileScreen;

    final body = Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Service Categories',
          style: TextStyle(
            fontSize: theme.mobileTexts.h4.fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Add Category',
            onPressed: () => _showCategoryDialog(),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButtonMain(
        action: () => _showCategoryDialog(),
        color: theme.lightModeColor.secColor100,
        text: 'Add Category',
        theme: theme,
      ),
      body:
          categories.isEmpty
              ? Center(
                child: EmptyWidgetDisplayOnly(
                  icon: Icons.category_outlined,
                  title: 'No Custom Categories Yet',
                  subText:
                      'Create custom categories like Hair Care, Repairs, or Spa.',
                  height: 35,
                  theme: theme,
                ),
              )
              : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: categories.length,
                separatorBuilder:
                    (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final cat = categories[index];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(
                        6,
                      ),
                      border: Border.all(
                        color: Colors.grey.shade200,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.label_outline,
                          color:
                              theme
                                  .lightModeColor
                                  .prColor250,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            cat.name,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b2
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit',
                          onPressed:
                              () => _showCategoryDialog(
                                existing: cat,
                              ),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 20,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          onPressed:
                              () => _confirmDelete(cat),
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
    );

    if (isMobile) return body;
    return DesktopCenterContainer(mainWidget: body);
  }
}

class _ServiceCategoryDialog extends StatefulWidget {
  final ServiceCategoryClass? existing;

  const _ServiceCategoryDialog({this.existing});

  @override
  State<_ServiceCategoryDialog> createState() =>
      _ServiceCategoryDialogState();
}

class _ServiceCategoryDialogState
    extends State<_ServiceCategoryDialog> {
  late final TextEditingController _controller =
      TextEditingController(
        text: widget.existing?.name ?? '',
      );
  bool _isSaving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final theme = returnTheme(context, listen: false);
    final name = _controller.text.trim();
    if (name.isEmpty) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Category Name Empty',
              message:
                  'Category Name Cannot be empty. Please enter Category name and try again.',
            ),
      );
      return;
    }
    final provider = returnServiceCategoriesProvider();
    final duplicate = provider.categories().any(
      (c) =>
          c.uuid != widget.existing?.uuid &&
          c.name.trim().toLowerCase() == name.toLowerCase(),
    );
    if (duplicate) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Duplicate Category',
              message:
                  'A service category with this name already exists.',
            ),
      );
      return;
    }
    setState(() => _isSaving = true);
    if (widget.existing == null) {
      final dept =
          returnDepartmentProvider().currentDepartment();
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
      widget.existing!.name = name;
      widget.existing!.updatedAt = DateTime.now();
      await provider.updateCategory(widget.existing!);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final isNew = widget.existing == null;
    return DialogTemplate(
      theme: theme,
      title: isNew ? 'Create Category' : 'Edit Category',
      message: 'Enter Category Name',
      actionButtonText: isNew ? 'Create' : 'Save',
      action: _save,
      widget: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SizedBox(
          height: 120,
          width: 500,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 30.0,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  GeneralTextField(
                    title: 'Category Name *',
                    hint: 'e.g. Hair Care, Repairs, Spa',
                    controller: _controller,
                    lines: 1,
                    theme: theme,
                  ),
                ],
              ),
            ),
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
            final duplicate = categories.any(
              (c) => c.name.trim().toLowerCase() == name.toLowerCase(),
            );
            if (duplicate) {
              showDialog(
                context: ctx,
                builder:
                    (_) => InfoAlert(
                      theme: theme,
                      title: 'Category Exists',
                      message: 'A category named "$name" already exists.',
                    ),
              );
              return;
            }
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
  Future.delayed(
    const Duration(milliseconds: 300),
    newCatController.dispose,
  );
  return result;
}
