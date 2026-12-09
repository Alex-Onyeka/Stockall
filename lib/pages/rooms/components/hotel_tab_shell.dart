import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/desktop_page_container.dart';
import 'package:stockall/components/major/drawer_widget/my_drawer_widget.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/major/right_side_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';

// Desktop frame for the Rooms and Room Bookings pages.
//
// As a Home tab ([isMainTab]) it is laid out like Items, Storage and
// Sales: the side drawer on the left (a slide-out drawer when narrow),
// the page in a white card, and the right sidebar.
// Pushed (e.g. the Bookings of one room or one customer), the page is a
// white card centred between equal gaps.
class HotelTabShell extends StatefulWidget {
  final bool isMainTab;
  final Widget child;

  const HotelTabShell({
    super.key,
    required this.isMainTab,
    required this.child,
  });

  @override
  State<HotelTabShell> createState() => _HotelTabShellState();
}

class _HotelTabShellState extends State<HotelTabShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool isLogoutLoading = false;

  void _confirmLogout(ThemeProvider theme) {
    final safeContext = context;
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          message: 'You are about to Logout',
          title: 'Are you Sure?',
          action: () async {
            Navigator.of(dialogContext).pop();
            setState(() => isLogoutLoading = true);
            if (safeContext.mounted) {
              final res = await AuthService().signOut(
                context: safeContext,
                allowLogout: false,
              );
              if (res == 0 && mounted) {
                setState(() => isLogoutLoading = false);
              }
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final width = screenWidth(context);
    final notifications = returnNotificationProvider(context).notifications();
    final pushedGap =
        width < tabletScreenSmall
            ? 50.0
            : width < tabletScreen + 100
            ? 100.0
            : 230.0;
    return Scaffold(
      key: _scaffoldKey,
      drawer:
          widget.isMainTab
              ? MyDrawerWidgetDesktopMain(
                action: () => _confirmLogout(theme),
                theme: theme,
                notifications: notifications,
                globalKey: _scaffoldKey,
              )
              : null,
      body: Stack(
        children: [
          Row(
            spacing: 15,
            children: [
              if (widget.isMainTab)
                MyDrawerWidget(
                  globalKey: _scaffoldKey,
                  action: () => _confirmLogout(theme),
                  theme: theme,
                  notifications: notifications,
                )
              else
                SizedBox(width: pushedGap),
              Expanded(child: DesktopPageContainer(widget: widget.child)),
              if (widget.isMainTab)
                RightSideBar(theme: theme)
              else
                // The same gap on the right, so the card is centred.
                SizedBox(width: pushedGap),
            ],
          ),
          Visibility(
            visible: isLogoutLoading,
            child: returnCompProvider(
              context,
            ).showLoader(message: 'Logging Out...'),
          ),
        ],
      ),
    );
  }
}
