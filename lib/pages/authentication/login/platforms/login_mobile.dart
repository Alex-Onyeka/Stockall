import 'package:flutter/material.dart';
// import 'package:path/path.dart';
import 'package:provider/provider.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/authentication/base_page/base_page.dart';
import 'package:stockall/pages/authentication/components/email_text_field.dart';
import 'package:stockall/pages/authentication/explore_page/platforms/explore_desktop.dart';
import 'package:stockall/pages/authentication/forgot_password_page/forgot_password_page.dart';
import 'package:stockall/pages/authentication/login/components/easy_staff_login_section.dart';
import 'package:stockall/pages/authentication/login/components/login_mode_switcher.dart';
import 'package:stockall/pages/authentication/translations/auth_texts_en.dart';
import 'package:stockall/pages/authentication/translations/general.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:stockall/services/easy_staff_login_service.dart';

class LoginMobile extends StatefulWidget {
  final ThemeProvider theme;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController usernameController;
  final TextEditingController pinController;
  final bool isPinLogin;
  final ValueChanged<bool> onModeChanged;
  final bool useDemoLogin;

  const LoginMobile({
    super.key,
    required this.theme,
    required this.emailController,
    required this.passwordController,
    required this.usernameController,
    required this.pinController,
    required this.isPinLogin,
    required this.onModeChanged,
    required this.useDemoLogin,
  });

  @override
  State<LoginMobile> createState() => _LoginMobileState();
}

class _LoginMobileState extends State<LoginMobile> {
  bool issLoading = false;
  bool showwSuccess = false;
  bool _hasEasyStaffLogin = false;
  bool _useManualPinEntry = false;

  Future<void> _checkEasyStaffConfig() async {
    final configured = await EasyStaffLoginService().isConfigured();
    if (mounted) {
      setState(() => _hasEasyStaffLogin = configured);
    }
  }

  void _handleEasyLoginSuccess() {
    if (!mounted) return;
    setState(() {
      issLoading = false;
      showwSuccess = true;
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
    });
  }

  Future<void> checkInputs() async {
    if (widget.isPinLogin) {
      final attemptStatus = await EasyStaffLoginService().getAttemptStatus();
      if (!mounted) return;
      if (attemptStatus.isLocked) {
        final wait = EasyStaffLoginService.formatLockoutRemaining(
          attemptStatus.remainingLockout ??
              EasyStaffLoginService.lockoutDuration,
        );
        showDialog(
          context: context,
          builder: (context) => InfoAlert(
            theme: widget.theme,
            message:
                'Too many failed PIN attempts. Please wait $wait and try again.',
            title: 'PIN Login Locked',
          ),
        );
        return;
      }

      final username = widget.usernameController.text.trim();
      final pin = widget.pinController.text.trim();
      if (username.isEmpty || pin.length != 4) {
        showDialog(
          context: context,
          builder: (context) {
            var theme = Provider.of<ThemeProvider>(context);
            return InfoAlert(
              theme: theme,
              message: 'Please enter your username and 4-digit PIN.',
              title: General().emptyFields,
            );
          },
        );
        return;
      }

      setState(() => issLoading = true);
      final res = await AuthService().signInStaffWithPin(
        username: username,
        pin: pin,
      );
      if (!mounted) return;
      if (res.ok) {
        await EasyStaffLoginService().resetAttempts();
        if (!mounted) return;
        _handleEasyLoginSuccess();
      } else {
        setState(() => issLoading = false);
        String msg = res.message;
        if (res.code != 'network') {
          final updated = await EasyStaffLoginService().recordFailedAttempt();
          if (updated.isLocked) {
            final wait = EasyStaffLoginService.formatLockoutRemaining(
              updated.remainingLockout ?? EasyStaffLoginService.lockoutDuration,
            );
            msg =
                'Maximum attempts (${EasyStaffLoginService.maxPinAttempts}) reached. Please wait $wait before trying again.';
          } else {
            msg =
                '${res.message} (${updated.remainingAttempts} ${updated.remainingAttempts == 1 ? 'attempt' : 'attempts'} left)';
          }
        }
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => InfoAlert(
            theme: widget.theme,
            message: msg,
            title: General().authenticationError,
          ),
        );
      }
      return;
    }

    if (widget.emailController.text.isEmpty ||
        widget.passwordController.text.isEmpty) {
      showDialog(
        context: context,
        builder: (context) {
          var theme = Provider.of<ThemeProvider>(context);
          return InfoAlert(
            theme: theme,
            message:
                LoginPageTexts().pleaseFillOutAllFields,
            title: General().emptyFields,
          );
        },
      );
    } else if (!isValidEmail(widget.emailController.text)) {
      showDialog(
        context: context,
        builder: (context) {
          var theme = Provider.of<ThemeProvider>(context);
          return InfoAlert(
            theme: theme,
            message: General().emailIsBadlyFormatted,
            title: General().invalidEmail,
          );
        },
      );
    } else {
      setState(() {
        issLoading = true;
      });
      final cleanEmail = widget.emailController.text.trim().toLowerCase();
      final res = await AuthService().signInWithResult(
        cleanEmail,
        widget.passwordController.text,
      );
      if (!mounted) return;
      if (res.ok) {
        setState(() {
          issLoading = false;
          showwSuccess = true;
        });

        Future.delayed(const Duration(seconds: 2), () {
          if (!mounted) return;
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/',
            (_) => false,
          );
        });
      } else {
        setState(() {
          issLoading = false;
        });
        if (res.code == 'email_not_confirmed') {
          showDialog(
            context: context,
            builder: (dialogCtx) {
              return ConfirmationAlert(
                theme: widget.theme,
                title: 'Email Not Verified',
                message: res.message,
                actionButtonText: 'Resend Email',
                action: () async {
                  Navigator.of(dialogCtx).pop();
                  final resend = await AuthService()
                      .resendVerificationLinkWithResult(cleanEmail);
                  if (!mounted) return;
                  showDialog(
                    context: context,
                    builder: (c) => InfoAlert(
                      theme: widget.theme,
                      title: resend.ok ? 'Verification Sent' : 'Resend Failed',
                      message:
                          resend.ok
                              ? 'A verification email has been sent to $cleanEmail. Please verify your email and log in again.'
                              : resend.message,
                    ),
                  );
                },
              );
            },
          );
        } else {
          showDialog(
            context: context,
            builder: (context) {
              return InfoAlert(
                theme: widget.theme,
                message: res.message,
                title: General().authenticationError,
              );
            },
          );
        }
      }
    }
  }

  FocusNode passwordNode = FocusNode();
  FocusNode pinNode = FocusNode();

  @override
  void dispose() {
    passwordNode.dispose();
    pinNode.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _checkEasyStaffConfig();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.useDemoLogin) {
        widget.passwordController.text = 'test123';
        widget.emailController.text =
            'stockalltest@gmail.com';
        checkInputs();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: Colors.white,
            leading: InkWell(
              mouseCursor: SystemMouseCursors.click,
              onTap: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BasePage(),
                    ),
                  );
                }
              },
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 0,
                ),
                child: Icon(
                  color: Colors.grey,
                  Icons.arrow_back_ios_new_rounded,
                ),
              ),
            ),
            leadingWidth: 60,
            centerTitle: true,
            title: Row(
              spacing: 10,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(mainLogoIcon, height: 20),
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
            actions: [
              Opacity(
                opacity: 0.0,
                child: Padding(
                  padding: const EdgeInsets.only(
                    right: 20.0,
                  ),
                  child: Icon(Icons.clear),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 35.0,
              ),
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      SizedBox(height: 60),
                      Column(
                        spacing: 8,
                        children: [
                          Row(
                            children: [
                              Text(
                                style: TextStyle(
                                  color:
                                      widget
                                          .theme
                                          .lightModeColor
                                          .shadesColorBlack,
                                  fontSize:
                                      widget
                                          .theme
                                          .mobileTexts
                                          .h3
                                          .fontSize,
                                  fontWeight:
                                      widget
                                          .theme
                                          .mobileTexts
                                          .h3
                                          .fontWeightBold,
                                ),
                                General().welcomeBack,
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  style:
                                      Provider.of<
                                            ThemeProvider
                                          >(context)
                                          .mobileTexts
                                          .b1
                                          .textStyleNormal,
                                  LoginPageTexts()
                                      .pleaseFillInTheForm,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      SizedBox(height: 25),
                      LoginModeSwitcher(
                        theme: widget.theme,
                        isPinLogin: widget.isPinLogin,
                        onChanged: widget.onModeChanged,
                      ),
                      SizedBox(height: 25),
                      if (widget.isPinLogin &&
                          _hasEasyStaffLogin &&
                          !_useManualPinEntry)
                        EasyStaffLoginSection(
                          theme: widget.theme,
                          onLoginSuccess: _handleEasyLoginSuccess,
                          onSwitchToManual: () {
                            setState(() => _useManualPinEntry = true);
                          },
                        )
                      else if (widget.isPinLogin) ...[
                        if (_hasEasyStaffLogin)
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: TextButton.icon(
                                onPressed: () {
                                  setState(() => _useManualPinEntry = false);
                                },
                                icon: const Icon(
                                  Icons.people_outline_rounded,
                                  size: 16,
                                ),
                                label: const Text('Back to Staff List'),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ),
                          ),
                        StaffPinLoginFields(
                          theme: widget.theme,
                          usernameController: widget.usernameController,
                          pinController: widget.pinController,
                          pinFocusNode: pinNode,
                          onSubmit: checkInputs,
                        ),
                      ] else ...[
                        EmailTextField(
                          title: General().emailAddress,
                          hint: General().enterEmail,
                          isEmail: true,
                          controller: widget.emailController,
                          theme: widget.theme,
                          onSubmit: (value) {
                            passwordNode.requestFocus();
                          },
                        ),
                        SizedBox(height: 15),
                        EmailTextField(
                          focusNode: passwordNode,
                          title: General().password,
                          hint: General().enterPassword,
                          isEmail: false,
                          controller:
                              widget.passwordController,
                          theme: widget.theme,
                          onSubmit: (value) {
                            checkInputs();
                          },
                        ),
                      ],

                      SizedBox(height: 10),
                      Row(
                        spacing: 5,
                        mainAxisAlignment:
                            MainAxisAlignment.end,
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              mouseCursor:
                                  SystemMouseCursors.click,
                              onTap: () {
                                loginDemoAccountAction(
                                  context: context,
                                );
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.only(
                                      right: 10.0,
                                      top: 10,
                                      bottom: 10,
                                      left: 15,
                                    ),
                                child: Text(
                                  style: TextStyle(
                                    fontSize:
                                        widget
                                            .theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                    color:
                                        widget
                                            .theme
                                            .lightModeColor
                                            .secColor100,
                                  ),
                                  'Login Demo',
                                ),
                              ),
                            ),
                          ),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              mouseCursor:
                                  SystemMouseCursors.click,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) {
                                      return ForgotPasswordPage();
                                    },
                                  ),
                                );
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.only(
                                      right: 15.0,
                                      top: 10,
                                      bottom: 10,
                                      left: 10,
                                    ),
                                child: Text(
                                  style: TextStyle(
                                    fontSize:
                                        widget
                                            .theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                    color:
                                        widget
                                            .theme
                                            .lightModeColor
                                            .secColor100,
                                  ),
                                  LoginPageTexts()
                                      .forgetPassword,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      if (!(widget.isPinLogin &&
                          _hasEasyStaffLogin &&
                          !_useManualPinEntry))
                        MainButtonP(
                          themeProvider: widget.theme,
                          action: () {
                            checkInputs();
                          },
                          text: General().login,
                        ),
                      SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Visibility(
          visible: issLoading,
          child: returnCompProvider(
            context,
            listen: false,
          ).showLoader(message: General().loadingText),
        ),
        Visibility(
          visible: showwSuccess,
          child: returnCompProvider(
            context,
            listen: false,
          ).showSuccess(General().successfully),
        ),
      ],
    );
  }
}
