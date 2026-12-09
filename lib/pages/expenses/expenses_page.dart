import 'package:flutter/material.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/expenses/total_expenses/total_expenses.dart';

class ExpensesPage extends StatefulWidget {
  final bool? turnOnBackNavButton;
  final bool? isMain;
  const ExpensesPage({
    super.key,
    required this.isMain,
    this.turnOnBackNavButton,
  });

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnNavProvider(context, listen: false).navigate(6);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = returnNavProviderSingle();
      if (nav.currentPage == 6) {
        nav.navigate(0);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TotalExpenses(
      turnOff: widget.turnOnBackNavButton == false,
    );
  }
}
