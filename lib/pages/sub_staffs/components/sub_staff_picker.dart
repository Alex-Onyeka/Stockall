import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/main.dart';

// Picks sub-staff (the shop's sub-staff list, current department), e.g.
// room attendants or who does a room service. Those in [excludeUuids]
// aren't listed.
//
// [multiple]: tick several and confirm with [confirmText]; otherwise a
// tap picks one. Returns the picked sub-staff (empty when closed).
Future<List<TempSubStaff>> showSubStaffPicker({
  required BuildContext context,
  required String title,
  Set<String> excludeUuids = const {},
  bool multiple = false,
  String confirmText = 'Assign',
  bool roomAttendantsOnly = false,
}) async {
  final picked = await showDialog<List<TempSubStaff>>(
    context: context,
    builder:
        (_) => SubStaffPickerDialog(
          title: title,
          excludeUuids: excludeUuids,
          multiple: multiple,
          confirmText: confirmText,
          roomAttendantsOnly: roomAttendantsOnly,
        ),
  );
  return picked ?? const [];
}

class SubStaffPickerDialog extends StatefulWidget {
  final String title;
  final Set<String> excludeUuids;
  final bool multiple;
  final String confirmText;
  final bool roomAttendantsOnly;

  const SubStaffPickerDialog({
    super.key,
    required this.title,
    this.excludeUuids = const {},
    this.multiple = false,
    this.confirmText = 'Assign',
    this.roomAttendantsOnly = false,
  });

  @override
  State<SubStaffPickerDialog> createState() => _SubStaffPickerDialogState();
}

class _SubStaffPickerDialogState extends State<SubStaffPickerDialog> {
  final searchController = TextEditingController();
  final Set<String> selected = {};

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  List<TempSubStaff> _sourceList({required bool listen}) {
    final provider = returnSubStaffProvider(context: context, listen: listen);
    return widget.roomAttendantsOnly
        ? provider.roomAttendantSubStaffs()
        : provider.subStaffs();
  }

  List<TempSubStaff> _list() {
    final query = searchController.text.trim().toLowerCase();
    return _sourceList(listen: true).where((s) {
        if (s.uuid == null || widget.excludeUuids.contains(s.uuid)) {
          return false;
        }
        if (query.isEmpty) return true;
        return (s.staffName ?? '').toLowerCase().contains(query) ||
            (s.phone ?? '').toLowerCase().contains(query);
      }).toList()
      ..sort(
        (a, b) => (a.staffName ?? '').toLowerCase().compareTo(
          (b.staffName ?? '').toLowerCase(),
        ),
      );
  }

  // From the whole list, so ticks hidden by the search still count.
  void _confirm() {
    Navigator.of(context).pop(
      _sourceList(listen: false)
          .where((s) => selected.contains(s.uuid))
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final list = _list();
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    mouseCursor: SystemMouseCursors.click,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.clear, size: 20),
                  ),
                ],
              ),
              TextField(
                controller: searchController,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontSize: theme.mobileTexts.b2.fontSize),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search sub-staff',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child:
                    list.isEmpty
                        ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 25),
                          child: Text(
                            searchController.text.trim().isEmpty
                                ? 'No sub-staff to choose. Add sub-staff on the Sub-Staff page.'
                                : 'No sub-staff match this search.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        )
                        : ListView.separated(
                          shrinkWrap: true,
                          itemCount: list.length,
                          separatorBuilder:
                              (_, i) => Divider(
                                height: 1,
                                color: Colors.grey.shade200,
                              ),
                          itemBuilder: (_, i) {
                            final staff = list[i];
                            final isSelected = selected.contains(staff.uuid);
                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              mouseCursor: SystemMouseCursors.click,
                              leading: CircleAvatar(
                                radius: 16,
                                backgroundColor: Colors.grey.shade200,
                                child: Icon(
                                  Icons.person_outline_rounded,
                                  size: 18,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              title: Text(
                                staff.staffName ?? 'Sub-staff',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b2.fontSize,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle:
                                  staff.phone == null || staff.phone!.isEmpty
                                      ? null
                                      : Text(
                                        staff.phone!,
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b4.fontSize,
                                        ),
                                      ),
                              trailing:
                                  widget.multiple
                                      ? Checkbox(
                                        value: isSelected,
                                        onChanged:
                                            (_) => setState(() {
                                              isSelected
                                                  ? selected.remove(staff.uuid)
                                                  : selected.add(staff.uuid!);
                                            }),
                                      )
                                      : null,
                              onTap: () {
                                if (!widget.multiple) {
                                  Navigator.of(context).pop([staff]);
                                  return;
                                }
                                setState(() {
                                  isSelected
                                      ? selected.remove(staff.uuid)
                                      : selected.add(staff.uuid!);
                                });
                              },
                            );
                          },
                        ),
              ),
              if (widget.multiple) ...[
                const SizedBox(height: 15),
                MainButtonP(
                  themeProvider: theme,
                  text:
                      selected.isEmpty
                          ? widget.confirmText
                          : '${widget.confirmText} (${selected.length})',
                  action: selected.isEmpty ? null : _confirm,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
