import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/authentication/login/platforms/login_desktop.dart';
import 'package:stockall/pages/authentication/login/platforms/login_mobile.dart';
import 'package:stockall/providers/theme_provider.dart';

class LoginPage extends StatefulWidget {
  final bool useDemoLogin;
  const LoginPage({super.key, required this.useDemoLogin});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  TextEditingController emailController =
      TextEditingController();
  TextEditingController passwordController =
      TextEditingController();
  TextEditingController usernameController =
      TextEditingController();
  TextEditingController pinController =
      TextEditingController();

  bool checked = false;
  bool isPinLogin = false;

  @override
  void dispose() {
    super.dispose();
    emailController.dispose();
    passwordController.dispose();
    usernameController.dispose();
    pinController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var theme = Provider.of<ThemeProvider>(context);
    return GestureDetector(
      onTap:
          () =>
              FocusManager.instance.primaryFocus?.unfocus(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < mobileScreen) {
            return LoginMobile(
              useDemoLogin: widget.useDemoLogin,
              theme: theme,
              emailController: emailController,
              passwordController: passwordController,
              usernameController: usernameController,
              pinController: pinController,
              isPinLogin: isPinLogin,
              onModeChanged: (val) => setState(() => isPinLogin = val),
            );
          } else {
            return LoginDesktop(
              useDemoLogin: widget.useDemoLogin,
              theme: theme,
              emailController: emailController,
              passwordController: passwordController,
              usernameController: usernameController,
              pinController: pinController,
              isPinLogin: isPinLogin,
              onModeChanged: (val) => setState(() => isPinLogin = val),
            );
          }
        },
      ),
    );
  }
}
