import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/authentication/login/login_page.dart';
import 'package:stockall/pages/settings/components/use_screen_keyboard.dart';
import 'package:stockall/pages/settings/components/view_app_logs_widget.dart';
import 'package:stockall/pages/subscription_page/subscription_page.dart';
import 'package:stockall/providers/theme_provider.dart';

class ExploreDesktop extends StatefulWidget {
  final ThemeProvider theme;
  const ExploreDesktop({super.key, required this.theme});

  @override
  State<ExploreDesktop> createState() =>
      _ExploreDesktopState();
}

class _ExploreDesktopState extends State<ExploreDesktop> {
  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Scaffold(
      body: DesktopCenterContainer(
        mainWidget: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 15.0,
              vertical: 10.0,
            ),
            child: Column(
              children: [
                SizedBox(height: 10),
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  spacing: 5,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          20,
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                        },
                        mouseCursor:
                            SystemMouseCursors.click,
                        child: Padding(
                          padding: EdgeInsetsGeometry.all(
                            10,
                          ),
                          child: Icon(
                            size: 22,
                            color: Colors.grey,
                            Icons
                                .arrow_back_ios_new_rounded,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      spacing: 10,
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          mainLogoIcon,
                          height: 20,
                        ),
                        Text(
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 25,
                            fontWeight:
                                widget
                                    .theme
                                    .mobileTexts
                                    .h3
                                    .fontWeightBold,
                          ),
                          appName,
                        ),
                      ],
                    ),
                    Opacity(
                      opacity: 0,
                      child: Padding(
                        padding: EdgeInsetsGeometry.all(10),
                        child: Icon(
                          size: 22,
                          color: Colors.grey,
                          Icons.arrow_back_ios_new_rounded,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 15),
                LoginDemoSectionWidget(theme: theme),
                SizedBox(height: 20),
                ContactSupportSectionWidget(theme: theme),
                SizedBox(height: 20),
                ExploreSettingsSectionWidget(theme: theme),
                SizedBox(height: 15),
                ExploreAppVersionWidget(
                  theme: theme,
                  isDesktop: true,
                ),
                SizedBox(height: 20),
                MainButtonTransparent(
                  themeProvider: widget.theme,
                  constraints: BoxConstraints(),
                  text: 'Go Back',
                  action: () {
                    Navigator.of(context).pop();
                  },
                ),
                SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginDemoSectionWidget extends StatelessWidget {
  const LoginDemoSectionWidget({
    super.key,
    required this.theme,
  });

  final ThemeProvider theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        vertical: 20,
        horizontal: 25,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: const Color.fromARGB(20, 0, 0, 0),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        spacing: 5,
        children: [
          Text(
            style: TextStyle(
              fontSize: theme.mobileTexts.h4.fontSize,
              fontWeight: FontWeight.bold,
            ),
            'Try Out Demo?',
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.normal,
                  ),
                  'Do you want to try the app with a DEMO ACCOUNT, before proceeding to create your own Account and Store?',
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  'Click The Button Below to Login to a Demo Account',
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          ActionButtonAlt(
            text: 'Login Demo',
            icon: Icon(
              size: 20,
              color: Colors.white,
              Icons.login,
            ),
            action: () {
              loginDemoAccountAction(context: context);
            },
          ),
        ],
      ),
    );
  }
}

void loginDemoAccountAction({
  required BuildContext context,
}) {
  var theme = returnTheme(context, listen: false);
  showDialog(
    context: context,
    builder: (confirmContext) {
      return ConfirmationAlert(
        theme: theme,
        message:
            'You are about use a demo account to Explore the Software. Are you sure you want to Proceed?',
        title: 'Login Demo Account?',
        action: () {
          Navigator.of(confirmContext).pop();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) {
                return LoginPage(useDemoLogin: true);
              },
            ),
          );
        },
      );
    },
  );
}

class ContactSupportSectionWidget extends StatelessWidget {
  const ContactSupportSectionWidget({
    super.key,
    required this.theme,
  });

  final ThemeProvider theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        vertical: 20,
        horizontal: 25,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: const Color.fromARGB(20, 0, 0, 0),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        spacing: 5,
        children: [
          Text(
            style: TextStyle(
              fontSize: theme.mobileTexts.h4.fontSize,
              fontWeight: FontWeight.bold,
            ),
            'Contact Customer Care?',
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.normal,
                  ),
                  'Would You Like to Speak With Our Customer Care for Assistance and Information?',
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                phoneCall();
                copyToClipboard(
                  context: context,
                  text: getContactPhoneNumber(
                    formatIndex: 2,
                  ),
                );
              },
              mouseCursor: SystemMouseCursors.click,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  spacing: 5,
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [
                    Text(
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                      'CALL:',
                    ),
                    Icon(
                      size: 20,
                      color: Colors.grey,
                      Icons.phone,
                    ),
                    Text(
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.bold,
                        color:
                            theme
                                .lightModeColor
                                .secColor200,
                      ),
                      getContactPhoneNumber(formatIndex: 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: 10),
          ActionButtonAlt(
            text: 'Chat On Whatsapp',
            icon: Icon(
              size: 20,
              color: Colors.white,
              Icons.wechat_rounded,
            ),
            action: () {
              openWhatsApp();
            },
          ),
        ],
      ),
    );
  }
}

class ExploreSettingsSectionWidget extends StatelessWidget {
  const ExploreSettingsSectionWidget({
    super.key,
    required this.theme,
  });

  final ThemeProvider theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        vertical: 15,
        horizontal: 15,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: const Color.fromARGB(20, 0, 0, 0),
            blurRadius: 10,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            NavListTileDesktopAlt(
              height: 18,
              action: () {
                showPrinterSettingsDialog(context);
              },
              title: 'Printer Settings',
              icon: Icons.print_outlined,
            ),
            const UseScreenKeyboard(isExplore: true),
            NavListTileDesktopAlt(
              height: 18,
              action: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (context) => SubscriptionPage(),
                  ),
                );
              },
              title: 'View Subscription Plans',
              icon: Icons.workspace_premium_outlined,
            ),
            NavListTileDesktopAlt(
              height: 18,
              action: () async {
                showDialog(
                  context: context,
                  builder: (context) {
                    return ConfirmationAlert(
                      theme: theme,
                      message:
                          'You are about to download and install our official Native application, for better experience.',
                      title:
                          screenWidth(context) >
                                  tabletScreenSmall
                              ? 'Proceed to Download Desktop App'
                              : 'Proceed to Download Mobile App',
                      action: () async {
                        Navigator.of(context).pop();
                        await downloadApkFromApp(
                          context: context,
                        );
                      },
                    );
                  },
                );
              },
              title:
                  screenWidth(context) > tabletScreenSmall
                      ? 'Download Desktop App'
                      : 'Download Mobile App',
              icon: Icons.download_outlined,
            ),
            NavListTileDesktopAlt(
              height: 20,
              action: () async {
                await launchUrlMain(
                  "https://stockallsolution.com/help-center",
                );
              },
              title: 'Visit Help Center',
              icon: Icons.people_alt_outlined,
            ),
            NavListTileDesktopAlt(
              height: 18,
              action: () async {
                await launchUrlMain(
                  "https://stockallsolution.com/privacy-policy",
                );
              },
              title: 'Privacy P. & Terms/C.',
              icon: Icons.menu_book_rounded,
            ),
            NavListTileDesktopAlt(
              height: 18,
              action: () async {
                await launchUrlMain(
                  "https://stockallsolution.com",
                );
              },
              title: 'Go to Website.',
              icon: Icons.language_rounded,
            ),
            const ViewAppLogsWidget(),
          ],
        ),
      ),
    );
  }
}

class ExploreAppVersionWidget extends StatelessWidget {
  const ExploreAppVersionWidget({
    super.key,
    required this.theme,
    required this.isDesktop,
  });

  final ThemeProvider theme;
  final bool isDesktop;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.transparent,
      height: 20,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 10.0,
        ),
        child: Row(
          spacing: 10,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              style: TextStyle(
                color: Colors.grey.shade900,
                fontSize: theme.mobileTexts.b4.fontSize,
                fontStyle: FontStyle.italic,
              ),
              'Current Version:',
            ),
            Text(
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontStyle: FontStyle.italic,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.bold,
              ),
              isDesktop
                  ? appVersionDesktop.toString()
                  : appVersionMobile.toString(),
            ),
          ],
        ),
      ),
    );
  }
}

class ActionButtonAlt extends StatelessWidget {
  final Function()? action;
  final String text;
  final Icon? icon;

  const ActionButtonAlt({
    super.key,
    this.action,
    required this.text,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: theme.lightModeColor.prColor300,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: theme.lightModeColor.prColor200,
            width: 1,
          ),
        ),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: () {
            action != null
                ? action!()
                : Navigator.of(context).pop();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 8),

            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 5,
                children: [
                  Text(
                    style: TextStyle(
                      color: Colors.white,
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                    text,
                  ),
                  Visibility(
                    visible: icon != null,
                    child: icon ?? Container(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
