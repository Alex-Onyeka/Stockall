import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/desktop_page_container.dart';
import 'package:stockall/components/major/drawer_widget/my_drawer_widget.dart';
import 'package:stockall/components/major/right_side_bar.dart';
import 'package:stockall/components/my_calculator_desktop.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/services/auth_service.dart';

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});

  @override
  State<CalculatorPage> createState() =>
      _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  bool isLoading = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnNavProvider(context, listen: false).navigate(12);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = returnNavProviderSingle();
      if (nav.currentPage == 12) {
        nav.navigate(0);
      }
    });
    super.dispose();
  }

  final GlobalKey<ScaffoldState> _scaffoldKey =
      GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return Scaffold(
            endDrawer:
                isWaitressRole()
                    ? Drawer(
                      width: 260,
                      child: RightSideBar(
                        theme: theme,
                        isMobileDrawer: true,
                        isCalculatorPage: true,
                      ),
                    )
                    : null,
            appBar: appBar(
              context: context,
              title: 'Calculator',
              widget:
                  isWaitressRole()
                      ? Builder(
                        builder:
                            (drawerCtx) => IconButton(
                              tooltip: 'Menu',
                              onPressed: () {
                                Scaffold.of(
                                  drawerCtx,
                                ).openEndDrawer();
                              },
                              icon: const Icon(
                                Icons.menu_rounded,
                              ),
                            ),
                      )
                      : null,
            ),
            body: const SafeArea(
              child: MyCalculatorDesktop(showHeader: false),
            ),
          );
        }
        return Stack(
          children: [
            Container(
              color: Colors.white,
              child: Row(
                spacing: 15,
                children: [
                  if (!isWaitressRole())
                    MyDrawerWidget(
                      globalKey: _scaffoldKey,
                      action: () {
                        var safeContext = context;
                        showDialog(
                          context: context,
                          builder: (context) {
                            return ConfirmationAlert(
                              theme: theme,
                              message:
                                  'You are about to Logout',
                              title: 'Are you Sure?',
                              action: () async {
                                Navigator.of(context).pop();
                                setState(() {
                                  isLoading = true;
                                });
                                if (safeContext.mounted) {
                                  var res = await AuthService()
                                      .signOut(
                                        context: safeContext,
                                        allowLogout: false,
                                      );
                                  if (res == 0 &&
                                      safeContext.mounted) {
                                    setState(() {
                                      isLoading = false;
                                    });
                                  }
                                }
                              },
                            );
                          },
                        );
                      },
                      theme: theme,
                      notifications:
                          returnNotificationProvider(
                                context,
                              ).notifications().isEmpty
                              ? []
                              : returnNotificationProvider(
                                context,
                              ).notifications(),
                    )
                  else
                    const SizedBox(width: 5),
                  Expanded(
                    child: DesktopPageContainer(
                      widget: MyCalculatorDesktop(),
                    ),
                  ),
                  RightSideBar(
                    theme: theme,
                    isCalculatorPage: true,
                  ),
                ],
              ),
            ),
            Visibility(
              visible: isLoading,
              child: returnCompProvider(
                context,
              ).showLoader(message: 'Logging Out...'),
            ),
          ],
        );
      },
    );
  }
}
