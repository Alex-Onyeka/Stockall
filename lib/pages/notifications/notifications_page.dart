import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/notifications/platforms/notifications_desktop.dart';
import 'package:stockall/pages/notifications/platforms/notifications_mobile.dart';

class NotificationsPage extends StatefulWidget {
  final bool? turnOn;
  const NotificationsPage({super.key, this.turnOn});

  @override
  State<NotificationsPage> createState() =>
      _NotificationsPageState();
}

class _NotificationsPageState
    extends State<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnNavProvider(context, listen: false).navigate(13);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = returnNavProviderSingle();
      if (nav.currentPage == 13) {
        nav.navigate(0);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return NotificationsMobile();
        } else {
          return NotificationsDesktop(
            turnOn: widget.turnOn,
          );
        }
      },
    );
  }
}
