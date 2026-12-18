import 'package:flutter/material.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/platforms/sub_staff_details_desktop.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/platforms/sub_staff_details_mobile.dart';

class SubStaffDetailsPage extends StatefulWidget {
  final String uuid;
  const SubStaffDetailsPage({super.key, required this.uuid});

  @override
  State<SubStaffDetailsPage> createState() =>
      _SubStaffDetailsPageState();
}

class _SubStaffDetailsPageState
    extends State<SubStaffDetailsPage> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final today = resolveBusinessDate(DateTime.now());
      final sevenDaysAgo = today.subtract(const Duration(days: 6));

      var staff = returnSubStaffProvider().getSubStaffByIdMain(
        widget.uuid,
      );
      if (staff == null) {
        if (mounted) setState(() => _loading = true);
        try {
          await returnSubStaffProvider().getSubStaffs();
          staff = returnSubStaffProvider().getSubStaffByIdMain(
            widget.uuid,
          );
        } catch (e) {
          await mainLocalLog('SubStaff details fetch failed: $e');
        }
        if (mounted) setState(() => _loading = false);
      }

      if (staff == null) return;

      try {
        await returnStorageItemHistoryProvider().getItemHistories(
          startDate: sevenDaysAgo,
          endDate: today,
        );
      } catch (e) {
        await mainLocalLog(
          'SubStaff storage histories fetch failed: $e',
        );
      }

      try {
        await returnReceiptProviderSingle().loadReceipts(
          shopId(),
          startDate: sevenDaysAgo,
          endDate: today,
        );
      } catch (e) {
        await mainLocalLog('SubStaff sales fetch failed: $e');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final subStaff = returnSubStaffProvider(
      context: context,
    ).getSubStaffByIdMain(widget.uuid);
    if (subStaff == null) {
      return _SubStaffMissing(loading: _loading);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return SubStaffDetailsPageMobile(subStaff: subStaff);
        } else {
          return SubStaffDetailsPageDesktop(subStaff: subStaff);
        }
      },
    );
  }
}

class _SubStaffMissing extends StatelessWidget {
  final bool loading;
  const _SubStaffMissing({required this.loading});

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          mouseCursor: SystemMouseCursors.click,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
      ),
      body: Center(
        child:
            loading
                ? const CircularProgressIndicator()
                : Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    const Icon(
                      Icons.person_off_outlined,
                      size: 40,
                      color: Colors.grey,
                    ),
                    Text(
                      'Sub Staff not found',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'It may have been deleted.',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Back'),
                    ),
                  ],
                ),
      ),
    );
  }
}
