import 'package:flutter/material.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/authentication/translations/general.dart';
import 'package:stockall/pages/home/home.dart';

class LaunchScreen extends StatefulWidget {
  const LaunchScreen({super.key});

  @override
  State<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends State<LaunchScreen> {
  bool _navigated = false;

  void _navigateIfReady(bool isLoadingMain) {
    if (_navigated || isLoadingMain || !mounted) return;
    _navigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const Home()),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _navigateIfReady(
      returnNavProvider(context, listen: false).isLoadingMain,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoadingMain = returnNavProvider(context).isLoadingMain;
    _navigateIfReady(isLoadingMain);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: returnCompProvider(
          context,
          listen: false,
        ).showLoader(message: General().loadingText),
      ),
    );
  }
}
