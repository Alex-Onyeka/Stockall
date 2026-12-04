import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';
import 'package:stockall/providers/theme_provider.dart';

class RoomAttendantTile extends StatelessWidget {
  final RoomAttendantClass attendant;
  final ThemeProvider theme;
  final VoidCallback action;

  const RoomAttendantTile({
    super.key,
    required this.attendant,
    required this.theme,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    final initial =
        attendant.name.trim().isNotEmpty
            ? attendant.name.trim().characters.first.toUpperCase()
            : 'A';
    final subtitle =
        (attendant.phone != null && attendant.phone!.trim().isNotEmpty)
            ? attendant.phone!.trim()
            : (attendant.email != null && attendant.email!.trim().isNotEmpty)
            ? attendant.email!.trim()
            : (attendant.departmentName ?? 'Room Attendant');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7.0),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: action,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 15.0,
              vertical: 15,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    spacing: 15,
                    children: [
                      Container(
                        height: 40,
                        width: 40,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey.shade100,
                        ),
                        child: Center(
                          child: Text(
                            initial,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              height: 1,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              attendant.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b2.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.lightModeColor.secColor200,
                                fontWeight: FontWeight.normal,
                                fontSize: theme.mobileTexts.b3.fontSize,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
