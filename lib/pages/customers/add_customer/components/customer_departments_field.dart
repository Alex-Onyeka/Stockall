import 'package:flutter/material.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/main.dart';

/// The "Departments" field of Edit Customer (mobile and desktop). It
/// opens the same departments sheet as Add/Edit Item and changes
/// [selected] (department uuids) in place; [onChanged] runs after.
class CustomerDepartmentsField extends StatelessWidget {
  final List<String> selected;
  final VoidCallback onChanged;

  const CustomerDepartmentsField({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  String _label() {
    if (selected.isEmpty) return 'Select Department(s)';
    if (selected.length == 1) {
      return returnDepartmentProvider().departments
              .where((d) => d.uuid == selected.first)
              .firstOrNull
              ?.name ??
          '(1) Department Selected';
    }
    return '(${selected.length}) Departments Selected';
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final hasAny = selected.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        Text(
          'Departments',
          style: theme.mobileTexts.b3.textStyleBold,
        ),
        InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: () {
            GeneralSettingsAuthAction().manageDeparmtmentsAction(
              context: context,
              action: () {
                departmentsBottomSheet(
                  context,
                  onChanged,
                  selected: selected,
                  subtitle: 'Select Customer Department(s)',
                );
              },
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              border: Border.all(
                color:
                    hasAny
                        ? theme.lightModeColor.prColor300
                        : Colors.grey,
                width: hasAny ? 1.3 : 1,
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Text(
                      _label(),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        fontWeight: hasAny ? FontWeight.bold : null,
                        color: hasAny ? null : Colors.grey.shade500,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  mouseCursor: SystemMouseCursors.click,
                  tooltip: 'Remove from every department',
                  onPressed: () {
                    selected.clear();
                    onChanged();
                  },
                  icon: const Icon(Icons.clear),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
