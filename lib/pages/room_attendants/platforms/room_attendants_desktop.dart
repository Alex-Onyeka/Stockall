import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/major/empty_widget_display.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/room_attendants/components/room_attendant_form_dialog.dart';
import 'package:stockall/pages/room_attendants/components/room_attendant_tile.dart';
import 'package:stockall/pages/room_attendants/room_attendant_details/room_attendant_details_page.dart';

class RoomAttendantsDesktop extends StatefulWidget {
  const RoomAttendantsDesktop({super.key});

  @override
  State<RoomAttendantsDesktop> createState() => _RoomAttendantsDesktopState();
}

class _RoomAttendantsDesktopState extends State<RoomAttendantsDesktop> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _refresh();
      }
    });
  }

  Future<void> _refresh() async {
    await returnRoomAttendantsProvider().getAttendants();
  }

  Future<void> _addAttendant() async {
    final saved = await showRoomAttendantFormDialog(context: context);
    if (saved && mounted) {
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final attendants =
        returnRoomAttendantsProvider(context: context).attendants();

    return DesktopCenterContainer(
      mainWidget: Scaffold(
        backgroundColor: Colors.white,
        floatingActionButton:
            authorization(authorized: Authorizations().createRoomAttendants)
                ? FloatingActionButtonMain(
                  theme: theme,
                  action: _addAttendant,
                  color: theme.lightModeColor.prColor300,
                  text: 'Add New Attendant',
                )
                : null,
        body: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 20,
                      ),
                      child: const Icon(
                        color: Colors.grey,
                        size: 20,
                        Icons.arrow_back_ios_new_rounded,
                      ),
                    ),
                  ),
                ),
                Column(
                  spacing: 6,
                  children: [
                    Text(
                      'Room Attendants',
                      style: TextStyle(
                        color: theme.lightModeColor.shadesColorBlack,
                        fontSize: theme.mobileTexts.h3.fontSize,
                        fontWeight: theme.mobileTexts.h3.fontWeightBold,
                      ),
                    ),
                    Text(
                      'Manage Your Room Attendants',
                      style: theme.mobileTexts.b1.textStyleNormal,
                    ),
                  ],
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: _refresh,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 20,
                      ),
                      child: const Icon(
                        color: Colors.grey,
                        size: 20,
                        Icons.refresh,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Expanded(
              child:
                  attendants.isEmpty
                      ? EmptyWidgetDisplay(
                        title: 'Empty Room Attendants List',
                        subText:
                            'You have not created any room attendants yet.',
                        buttonText: 'Add Room Attendant',
                        svg: productIconSvg,
                        theme: theme,
                        height: 30,
                        action:
                            authorization(
                                  authorized:
                                      Authorizations().createRoomAttendants,
                                )
                                ? _addAttendant
                                : _refresh,
                        altAction: _refresh,
                        altActionText: 'Refresh List',
                        altIcon: Icons.refresh_rounded,
                      )
                      : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 15.0),
                        child: RefreshIndicator(
                          onRefresh: _refresh,
                          backgroundColor: Colors.white,
                          color: theme.lightModeColor.prColor300,
                          displacement: 10,
                          child: ListView.builder(
                            itemCount: attendants.length,
                            itemBuilder: (context, index) {
                              final attendant = attendants[index];
                              return RoomAttendantTile(
                                attendant: attendant,
                                theme: theme,
                                action: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (_) => RoomAttendantDetailsPage(
                                            attendantUuid: attendant.uuid,
                                          ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),
            ),
          ],
        ),
      ),
    );
  }
}
