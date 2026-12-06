import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';

// Picks room attendants (current department). Those in [excludeUuids] aren't listed.
//
// [multiple]: tick several and confirm with [confirmText]; otherwise a
// tap picks one. Returns the picked attendants (empty when closed).
Future<List<RoomAttendantClass>> showRoomAttendantPicker({
  required BuildContext context,
  required String title,
  Set<String> excludeUuids = const {},
  bool multiple = false,
  String confirmText = 'Assign',
}) async {
  final picked = await showDialog<List<RoomAttendantClass>>(
    context: context,
    builder:
        (_) => RoomAttendantPickerDialog(
          title: title,
          excludeUuids: excludeUuids,
          multiple: multiple,
          confirmText: confirmText,
        ),
  );
  return picked ?? const [];
}

class RoomAttendantPickerDialog extends StatefulWidget {
  final String title;
  final Set<String> excludeUuids;
  final bool multiple;
  final String confirmText;

  const RoomAttendantPickerDialog({
    super.key,
    required this.title,
    this.excludeUuids = const {},
    this.multiple = false,
    this.confirmText = 'Assign',
  });

  @override
  State<RoomAttendantPickerDialog> createState() =>
      _RoomAttendantPickerDialogState();
}

class _RoomAttendantPickerDialogState extends State<RoomAttendantPickerDialog> {
  final searchController = TextEditingController();
  final Set<String> selected = {};
  bool isRefreshing = false;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (isRefreshing) return;
    setState(() => isRefreshing = true);
    try {
      await returnRoomAttendantsProvider(
        context: context,
        listen: false,
      ).getAttendants();
    } finally {
      if (mounted) setState(() => isRefreshing = false);
    }
  }

  List<RoomAttendantClass> _list() {
    final query = searchController.text.trim().toLowerCase();
    return returnRoomAttendantsProvider(context: context).attendants().where((
        a,
      ) {
        if (widget.excludeUuids.contains(a.uuid)) {
          return false;
        }
        if (query.isEmpty) return true;
        return a.name.toLowerCase().contains(query) ||
            (a.phone ?? '').toLowerCase().contains(query);
      }).toList()
      ..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
  }

  Future<void> _confirm() async {
    final theme = returnTheme(context, listen: false);
    if (selected.isEmpty) {
      await showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'No Attendant Selected',
              message: 'Please select at least one room attendant first.',
            ),
      );
      return;
    }

    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Assign Attendant${selected.length > 1 ? 's' : ''}?',
      message:
          'Are you sure you want to assign ${selected.length} selected room attendant${selected.length > 1 ? 's' : ''}?',
    );
    if (!ok || !mounted) return;

    Navigator.of(context).pop(
      returnRoomAttendantsProvider(
        context: context,
        listen: false,
      ).attendants().where((a) => selected.contains(a.uuid)).toList(),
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
                  isRefreshing
                      ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                      : IconButton(
                        tooltip: 'Refresh Attendants',
                        mouseCursor: SystemMouseCursors.click,
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh, size: 20),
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
                  hintText: 'Search room attendants',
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
                                ? 'No room attendants to choose. Add attendants in General Settings > Manage Room Attendants.'
                                : 'No room attendants match this search.',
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
                            final attendant = list[i];
                            final isSelected = selected.contains(
                              attendant.uuid,
                            );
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
                                attendant.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b2.fontSize,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle:
                                  attendant.phone == null ||
                                          attendant.phone!.isEmpty
                                      ? null
                                      : Text(
                                        attendant.phone!,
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
                                                  ? selected.remove(
                                                    attendant.uuid,
                                                  )
                                                  : selected.add(
                                                    attendant.uuid,
                                                  );
                                            }),
                                      )
                                      : null,
                              onTap: () {
                                if (!widget.multiple) {
                                  Navigator.of(context).pop([attendant]);
                                  return;
                                }
                                setState(() {
                                  isSelected
                                      ? selected.remove(attendant.uuid)
                                      : selected.add(attendant.uuid);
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
                  action: _confirm,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
