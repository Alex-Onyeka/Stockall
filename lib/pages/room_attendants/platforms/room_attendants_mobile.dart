import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/major/empty_widget_display.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/room_attendants/components/room_attendant_form_dialog.dart';
import 'package:stockall/pages/room_attendants/components/room_attendant_tile.dart';
import 'package:stockall/pages/room_attendants/room_attendant_details/room_attendant_details_page.dart';

class RoomAttendantsMobile extends StatefulWidget {
  const RoomAttendantsMobile({super.key});

  @override
  State<RoomAttendantsMobile> createState() => _RoomAttendantsMobileState();
}

class _RoomAttendantsMobileState extends State<RoomAttendantsMobile> {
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

    return Scaffold(
      floatingActionButton:
          authorization(authorized: Authorizations().createRoomAttendants)
              ? FloatingActionButtonMain(
                theme: theme,
                action: _addAttendant,
                color: theme.lightModeColor.prColor300,
                text: 'Add New Attendant',
              )
              : null,
      appBar: AppBar(
        toolbarHeight: 60,
        leading: IconButton(
          mouseCursor: SystemMouseCursors.click,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Padding(
            padding: EdgeInsets.only(left: 10.0, right: 5),
            child: Icon(Icons.arrow_back_ios_new_rounded),
          ),
        ),
        centerTitle: true,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Room Attendants',
              style: TextStyle(
                fontSize: theme.mobileTexts.h4.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${attendants.length} Attendant${attendants.length == 1 ? '' : 's'}',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            mouseCursor: SystemMouseCursors.click,
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.only(bottom: 20.0),
        child:
            attendants.isEmpty
                ? EmptyWidgetDisplay(
                  title: 'Empty Room Attendants List',
                  subText: 'You have not created any room attendants yet.',
                  buttonText: 'Add Room Attendant',
                  svg: productIconSvg,
                  theme: theme,
                  height: 30,
                  action:
                      authorization(
                            authorized: Authorizations().createRoomAttendants,
                          )
                          ? _addAttendant
                          : _refresh,
                  altAction: _refresh,
                  altActionText: 'Refresh List',
                  altIcon: Icons.refresh_rounded,
                )
                : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15.0),
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Expanded(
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
                    ],
                  ),
                ),
      ),
    );
  }
}
