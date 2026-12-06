import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/pages/rooms/add_room/components/room_draft.dart';
import 'package:stockall/pages/rooms/components/room_price_list_editor.dart';
import 'package:stockall/providers/theme_provider.dart';

// The "Add Multiple" switch at the top of Add Room.
class AddMultipleRoomsSwitch extends StatelessWidget {
  final ThemeProvider theme;
  final bool value;
  final VoidCallback onToggle;

  const AddMultipleRoomsSwitch({
    super.key,
    required this.theme,
    required this.value,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    'Add Multiple',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b1.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Add several rooms at once. Discount, categories, departments and availability can be edited per room afterwards.',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            MyToggleButton(theme: theme, boolValue: value, toggle: onToggle),
          ],
        ),
      ),
    );
  }
}

// The cards of "Add Multiple", built lazily so ~50 stay smooth. The "+"
// and Create Rooms buttons are the list's last item.
class MultiRoomList extends StatelessWidget {
  final ThemeProvider theme;
  final List<RoomDraft> drafts;
  final ScrollController controller;
  final EdgeInsets padding;
  final double maxWidth;
  final bool isSaving;
  final VoidCallback onAdd;
  final void Function(RoomDraft draft) onRemove;
  final VoidCallback onCreate;

  const MultiRoomList({
    super.key,
    required this.theme,
    required this.drafts,
    required this.controller,
    required this.padding,
    this.maxWidth = double.infinity,
    required this.isSaving,
    required this.onAdd,
    required this.onRemove,
    required this.onCreate,
  });

  Widget _constrained(Widget child) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: controller,
      padding: padding,
      itemCount: drafts.length + 1,
      itemBuilder: (context, index) {
        if (index == drafts.length) return _constrained(_footer());
        final draft = drafts[index];
        return _constrained(
          Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: RoomDraftCard(
              key: ValueKey(draft.uuid),
              theme: theme,
              draft: draft,
              number: index + 1,
              canRemove: drafts.length > 1,
              onRemove: () => onRemove(draft),
            ),
          ),
        );
      },
    );
  }

  Widget _footer() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            foregroundColor: theme.lightModeColor.prColor300,
            side: BorderSide(color: theme.lightModeColor.prColor300),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text(
            'Add Another Room',
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 30),
        MainButtonP(
          themeProvider: theme,
          text: isSaving ? 'Creating...' : 'Create Rooms',
          action: onCreate,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// One room of "Add Multiple": name, prices and the two checkboxes.
// Its own setState, so editing one card doesn't rebuild the others.
class RoomDraftCard extends StatefulWidget {
  final ThemeProvider theme;
  final RoomDraft draft;
  final int number;
  final bool canRemove;
  final VoidCallback onRemove;

  const RoomDraftCard({
    super.key,
    required this.theme,
    required this.draft,
    required this.number,
    required this.canRemove,
    required this.onRemove,
  });

  @override
  State<RoomDraftCard> createState() => _RoomDraftCardState();
}

class _RoomDraftCardState extends State<RoomDraftCard> {
  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final draft = widget.draft;
    final roomName = draft.nameController.text.trim();
    return Container(
      padding: EdgeInsets.fromLTRB(15, 8, 15, draft.isExpanded ? 15 : 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            mouseCursor: SystemMouseCursors.click,
            onTap: () => setState(() => draft.isExpanded = !draft.isExpanded),
            child: SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      !draft.isExpanded && roomName.isNotEmpty
                          ? 'Entry ${widget.number} · $roomName'
                          : 'Entry ${widget.number}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                  ),
                  if (widget.canRemove)
                    IconButton(
                      tooltip: 'Remove Room',
                      mouseCursor: SystemMouseCursors.click,
                      onPressed: widget.onRemove,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: Colors.red.shade600,
                      ),
                    ),
                  Icon(
                    draft.isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: Colors.grey.shade700,
                  ),
                ],
              ),
            ),
          ),
          if (draft.isExpanded) ...[
            const SizedBox(height: 5),
            GeneralTextField(
              title: 'Room Name',
              hint: 'e.g. Room 101',
              controller: draft.nameController,
              focusNode: draft.nameFocus,
              lines: 1,
              theme: theme,
            ),
            const SizedBox(height: 20),
            RoomPriceListEditor(
              theme: theme,
              roomUuid: draft.uuid,
              prices: draft.prices,
              onChanged: (prices) => setState(() => draft.prices = prices),
            ),
            RoomCheckboxRow(
              theme: theme,
              title: 'Allow Stockall to Manage Room Availability?',
              value: draft.manageAvailability,
              onChanged:
                  (v) => setState(() => draft.manageAvailability = v),
              topPadding: 15,
            ),
            RoomCheckboxRow(
              theme: theme,
              title: 'Allow Custom Price?',
              value: draft.setCustomPrice,
              onChanged: (v) => setState(() => draft.setCustomPrice = v),
              topPadding: 5,
            ),
          ],
        ],
      ),
    );
  }
}
