import 'package:flutter/material.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/main.dart';

class RoomSelectOption {
  final String uuid;
  final String name;

  const RoomSelectOption({required this.uuid, required this.name});
}

// Multiple-choice bottom sheet, styled like the item departments sheet
// but keeping the selection locally (it doesn't touch the item form's
// selection in DataProvider). Returns the chosen uuids, or null when
// closed without confirming.
Future<List<String>?> showRoomMultiSelectSheet({
  required BuildContext context,
  required String title,
  required String subtitle,
  required List<RoomSelectOption> Function() options,
  required List<String> selected,
  required String emptyTitle,
  required String emptyText,
  String? manageText,
  Future<void> Function(BuildContext sheetContext)? onManage,
}) {
  final picked = {...selected};
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    backgroundColor: Colors.white,
    builder: (sheetContext) {
      final theme = returnTheme(sheetContext, listen: false);
      return StatefulBuilder(
        builder: (context, setState) {
          final items = options();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.9,
            minChildSize: 0.3,
            builder: (context, scrollController) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(30, 15, 30, 45),
                child: Column(
                  children: [
                    Center(
                      child: Container(
                        height: 4,
                        width: 80,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          color: Colors.grey.shade400,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b1.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b2.fontSize,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Done',
                          mouseCursor: SystemMouseCursors.click,
                          onPressed:
                              () => Navigator.of(
                                sheetContext,
                              ).pop(picked.toList()),
                          icon: const Icon(Icons.check),
                        ),
                      ],
                    ),
                    if (onManage != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () async {
                            await onManage(sheetContext);
                            setState(() {
                              // Drop choices that were deleted meanwhile.
                              final uuids =
                                  options().map((o) => o.uuid).toSet();
                              picked.removeWhere((u) => !uuids.contains(u));
                            });
                          },
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(
                            manageText ?? 'Manage',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child:
                            items.isEmpty
                                ? Material(
                                  color: Colors.white,
                                  child: EmptyWidgetDisplayOnly(
                                    title: emptyTitle,
                                    subText: emptyText,
                                    theme: theme,
                                    height: 30,
                                    icon: Icons.category_outlined,
                                  ),
                                )
                                : ListView.builder(
                                  controller: scrollController,
                                  itemCount: items.length,
                                  itemBuilder: (context, index) {
                                    final item = items[index];
                                    final isOn = picked.contains(item.uuid);
                                    void toggle() => setState(() {
                                      if (!picked.remove(item.uuid)) {
                                        picked.add(item.uuid);
                                      }
                                    });
                                    return Container(
                                      decoration: BoxDecoration(
                                        border: Border(
                                          top: BorderSide(
                                            color: Colors.grey.shade300,
                                          ),
                                        ),
                                      ),
                                      child: Material(
                                        color: Colors.white,
                                        child: ListTile(
                                          title: Text(
                                            item.name,
                                            style: TextStyle(
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b2
                                                      .fontSize,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          onTap: toggle,
                                          trailing: Checkbox(
                                            shape: const CircleBorder(
                                              side: BorderSide(),
                                            ),
                                            side: BorderSide(
                                              color: Colors.grey.shade400,
                                              width: 1.2,
                                            ),
                                            activeColor:
                                                theme
                                                    .lightModeColor
                                                    .prColor250,
                                            value: isOn,
                                            onChanged: (_) => toggle(),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}
