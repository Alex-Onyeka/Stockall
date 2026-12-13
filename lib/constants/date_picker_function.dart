import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/excel_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import 'package:syncfusion_flutter_xlsio/xlsio.dart'
    show Workbook, Range;

/// Quick-select presets shown in [mainDatePicker] below Single Day and Range.
enum QuickDatePreset {
  yesterday('View Yesterday'),
  thisWeek('This Week'),
  lastWeek('Last Week'),
  thisMonth('This Month'),
  lastMonth('Last Month'),
  thisYear('This Year'),
  lastYear('Last Year');

  final String label;
  const QuickDatePreset(this.label);
}

/// Resolves a [QuickDatePreset] into either a single day or an inclusive
/// `[firstDate, lastDate]` range (00:00:00 to 23:59:59).
({
  DateTime? singleDate,
  DateTime? firstDate,
  DateTime? lastDate,
})
resolveQuickDatePreset(
  QuickDatePreset preset, [
  DateTime? referenceNow,
]) {
  final now = referenceNow ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final endOfToday = DateTime(
    now.year,
    now.month,
    now.day,
    23,
    59,
    59,
  );

  switch (preset) {
    case QuickDatePreset.yesterday:
      final yesterday = DateTime(
        today.year,
        today.month,
        today.day - 1,
      );
      return (
        singleDate: yesterday,
        firstDate: null,
        lastDate: null,
      );
    case QuickDatePreset.thisWeek:
      final startOfWeek = DateTime(
        today.year,
        today.month,
        today.day - (today.weekday - 1),
      );
      return (
        singleDate: null,
        firstDate: startOfWeek,
        lastDate: endOfToday,
      );
    case QuickDatePreset.lastWeek:
      final startOfThisWeek = DateTime(
        today.year,
        today.month,
        today.day - (today.weekday - 1),
      );
      final startOfLastWeek = DateTime(
        startOfThisWeek.year,
        startOfThisWeek.month,
        startOfThisWeek.day - 7,
      );
      final endOfLastWeek = DateTime(
        startOfThisWeek.year,
        startOfThisWeek.month,
        startOfThisWeek.day - 1,
        23,
        59,
        59,
      );
      return (
        singleDate: null,
        firstDate: startOfLastWeek,
        lastDate: endOfLastWeek,
      );
    case QuickDatePreset.thisMonth:
      final startOfMonth = DateTime(
        today.year,
        today.month,
        1,
      );
      return (
        singleDate: null,
        firstDate: startOfMonth,
        lastDate: endOfToday,
      );
    case QuickDatePreset.lastMonth:
      final startOfLastMonth = DateTime(
        today.year,
        today.month - 1,
        1,
      );
      final endOfLastMonth = DateTime(
        today.year,
        today.month,
        0,
        23,
        59,
        59,
      );
      return (
        singleDate: null,
        firstDate: startOfLastMonth,
        lastDate: endOfLastMonth,
      );
    case QuickDatePreset.thisYear:
      final startOfYear = DateTime(today.year, 1, 1);
      return (
        singleDate: null,
        firstDate: startOfYear,
        lastDate: endOfToday,
      );
    case QuickDatePreset.lastYear:
      final startOfLastYear = DateTime(
        today.year - 1,
        1,
        1,
      );
      final endOfLastYear = DateTime(
        today.year - 1,
        12,
        31,
        23,
        59,
        59,
      );
      return (
        singleDate: null,
        firstDate: startOfLastYear,
        lastDate: endOfLastYear,
      );
  }
}

Future<dynamic> mainDatePicker({
  required BuildContext context,
  required ThemeProvider theme,
  Function(DateTime? date)? singleDate,
  Function(DateTime? firstDate, DateTime? lastDate)?
  rangeDate,
}) {
  return showDialog(
    context: context,
    builder: (dateContext) {
      return DialogTemplate(
        theme: theme,
        showBottomActionButtons: false,
        message:
            'Select to view A Single Date, A Date Range, or Quick Preset',
        title: 'Select Date',
        topRightWidget: IconButton(
          mouseCursor: SystemMouseCursors.click,
          onPressed: () {
            Navigator.of(dateContext).pop();
          },
          icon: Icon(size: 20, Icons.clear),
        ),
        action: () {},
        widget: Column(
          spacing: 10,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 20),
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: Colors.grey.shade300,
                  width: 1,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<QuickDatePreset>(
                  isExpanded: true,
                  dropdownColor: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: theme.lightModeColor.prColor300,
                  ),
                  hint: Text(
                    'Quick Date Select',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  items:
                      QuickDatePreset.values.map((preset) {
                        return DropdownMenuItem<
                          QuickDatePreset
                        >(
                          value: preset,
                          child: Text(
                            preset.label,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                  mouseCursor: SystemMouseCursors.click,
                  onChanged: (preset) {
                    if (preset == null) return;
                    Navigator.of(dateContext).pop();
                    final resolved = resolveQuickDatePreset(
                      preset,
                    );
                    if (resolved.singleDate != null) {
                      if (singleDate != null) {
                        singleDate(resolved.singleDate);
                      } else if (rangeDate != null) {
                        rangeDate(
                          resolved.singleDate,
                          resolved.singleDate!.add(
                            const Duration(
                              hours: 23,
                              minutes: 59,
                              seconds: 59,
                            ),
                          ),
                        );
                      }
                    } else if (resolved.firstDate != null &&
                        resolved.lastDate != null) {
                      rangeDate?.call(
                        resolved.firstDate,
                        resolved.lastDate,
                      );
                    }
                  },
                ),
              ),
            ),
            MainButtonP(
              themeProvider: theme,
              action: () {
                Navigator.of(dateContext).pop();
                if (rangeDate == null) {
                  myDatePickerAction(theme, context).then((
                    value,
                  ) {
                    if (value != null) {
                      singleDate?.call(value);
                    }
                  });
                } else {
                  _showSingleDayWithTimeDialog(
                    context: context,
                    theme: theme,
                    singleDate: singleDate,
                    rangeDate: rangeDate,
                  );
                }
              },
              text: 'Select Single Day',
            ),
            MainButtonTransparent(
              themeProvider: theme,
              constraints: BoxConstraints(),
              text: 'Select Range',
              action: () {
                Navigator.of(dateContext).pop();
                _showRangeWithTimeDialog(
                  context: context,
                  theme: theme,
                  rangeDate: rangeDate,
                );
              },
            ),
            SizedBox(height: 30),
          ],
        ),
      );
    },
  );
}

Widget _datePickerBox({
  required ThemeProvider theme,
  required String label,
  required VoidCallback onTap,
  VoidCallback? onClear,
  bool isPlaceholder = false,
}) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      mouseCursor: SystemMouseCursors.click,
      borderRadius: BorderRadius.circular(5),
      onTap: onTap,
      child: Container(
        height: 45,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                  color:
                      isPlaceholder
                          ? Colors.grey.shade600
                          : null,
                ),
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: Icon(
                  Icons.close,
                  size: 16,
                  color: Colors.grey.shade600,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

void _showSingleDayWithTimeDialog({
  required BuildContext context,
  required ThemeProvider theme,
  Function(DateTime? date)? singleDate,
  required Function(DateTime? firstDate, DateTime? lastDate)
  rangeDate,
}) {
  final now = DateTime.now();
  DateTime selectedDate = DateTime(now.year, now.month, now.day);
  TimeOfDay? startTime;
  TimeOfDay? endTime;
  String? errorText;

  showDialog(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          return DialogTemplate(
            theme: theme,
            actionButtonText: 'Confirm',
            title: 'Select Day & Time',
            message:
                'Pick a day. Leave times empty for the whole day, or set a start/end time.',
            topRightWidget: IconButton(
              mouseCursor: SystemMouseCursors.click,
              onPressed: () => Navigator.of(dialogContext).pop(),
              icon: const Icon(size: 20, Icons.clear),
            ),
            action: () {
              if (startTime == null && endTime == null) {
                singleDate?.call(selectedDate);
                Navigator.of(dialogContext).pop();
                return;
              }
              final start = withExactFilterTime(
                selectedDate,
                startTime ?? const TimeOfDay(hour: 0, minute: 0),
              );
              final end = withExactFilterTime(
                selectedDate,
                endTime ?? const TimeOfDay(hour: 23, minute: 59),
              );
              if (end.isBefore(start)) {
                setState(() {
                  errorText =
                      'End time cannot be earlier than start time.';
                });
                return;
              }
              rangeDate(start, end);
              Navigator.of(dialogContext).pop();
            },
            widget: Padding(
              padding: const EdgeInsets.only(top: 15.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  _datePickerBox(
                    theme: theme,
                    label: formatDateTime(selectedDate),
                    onTap: () {
                      myDatePickerAction(theme, context).then((
                        value,
                      ) {
                        if (value != null) {
                          setState(() {
                            selectedDate = value;
                            errorText = null;
                          });
                        }
                      });
                    },
                  ),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: _datePickerBox(
                          theme: theme,
                          label:
                              startTime != null
                                  ? formatTimeOfDay(startTime!)
                                  : 'From Time',
                          isPlaceholder: startTime == null,
                          onClear:
                              startTime == null
                                  ? null
                                  : () => setState(() {
                                    startTime = null;
                                    errorText = null;
                                  }),
                          onTap: () {
                            myTimePickerAction(
                              theme,
                              context,
                              initialTime: startTime,
                            ).then((value) {
                              if (value != null) {
                                setState(() {
                                  startTime = value;
                                  errorText = null;
                                });
                              }
                            });
                          },
                        ),
                      ),
                      Expanded(
                        child: _datePickerBox(
                          theme: theme,
                          label:
                              endTime != null
                                  ? formatTimeOfDay(endTime!)
                                  : 'To Time',
                          isPlaceholder: endTime == null,
                          onClear:
                              endTime == null
                                  ? null
                                  : () => setState(() {
                                    endTime = null;
                                    errorText = null;
                                  }),
                          onTap: () {
                            myTimePickerAction(
                              theme,
                              context,
                              initialTime: endTime,
                            ).then((value) {
                              if (value != null) {
                                setState(() {
                                  endTime = value;
                                  errorText = null;
                                });
                              }
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  if (errorText != null)
                    Text(
                      errorText!,
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: theme.mobileTexts.b4.fontSize,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

void _showRangeWithTimeDialog({
  required BuildContext context,
  required ThemeProvider theme,
  Function(DateTime? firstDate, DateTime? lastDate)? rangeDate,
}) {
  DateTime? firstDate;
  DateTime? lastDate;
  TimeOfDay? startTime;
  TimeOfDay? endTime;
  String? errorText;

  showDialog(
    context: context,
    builder: (rangeDialog) {
      return StatefulBuilder(
        builder: (context, setState) {
          return DialogTemplate(
            theme: theme,
            actionButtonText: 'Confirm',
            message:
                'Select start and end dates, and optionally specific times.',
            title: 'Select Range',
            action: () {
              if (firstDate == null) return;
              final effectiveEnd = lastDate ?? firstDate!;
              if (startTime == null && endTime == null) {
                rangeDate?.call(
                  firstDate,
                  effectiveEnd.add(
                    const Duration(
                      hours: 23,
                      minutes: 59,
                      seconds: 59,
                    ),
                  ),
                );
                Navigator.of(rangeDialog).pop();
                return;
              }
              final start =
                  startTime != null
                      ? withExactFilterTime(firstDate!, startTime!)
                      : fourAm(firstDate!);
              final end =
                  endTime != null
                      ? withExactFilterTime(effectiveEnd, endTime!)
                      : effectiveEnd.add(
                        const Duration(
                          hours: 23,
                          minutes: 59,
                          seconds: 59,
                        ),
                      );
              if (end.isBefore(start)) {
                setState(() {
                  errorText =
                      'End date/time cannot be earlier than start date/time.';
                });
                return;
              }
              rangeDate?.call(start, end);
              Navigator.of(rangeDialog).pop();
            },
            topRightWidget: IconButton(
              mouseCursor: SystemMouseCursors.click,
              onPressed: () => Navigator.of(rangeDialog).pop(),
              icon: const Icon(size: 20, Icons.clear),
            ),
            widget: Padding(
              padding: const EdgeInsets.only(top: 15.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: _datePickerBox(
                          theme: theme,
                          label:
                              firstDate != null
                                  ? formatDateTime(firstDate!)
                                  : 'Start Date',
                          isPlaceholder: firstDate == null,
                          onTap: () {
                            myDatePickerAction(
                              theme,
                              context,
                            ).then((value) {
                              if (value != null) {
                                setState(() {
                                  firstDate = value;
                                  errorText = null;
                                });
                              }
                            });
                          },
                        ),
                      ),
                      Expanded(
                        child: _datePickerBox(
                          theme: theme,
                          label:
                              lastDate != null
                                  ? formatDateTime(lastDate!)
                                  : 'End Date',
                          isPlaceholder: lastDate == null,
                          onTap: () {
                            myDatePickerAction(
                              theme,
                              context,
                            ).then((value) {
                              if (value != null) {
                                setState(() {
                                  lastDate = value;
                                  errorText = null;
                                });
                              }
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: _datePickerBox(
                          theme: theme,
                          label:
                              startTime != null
                                  ? formatTimeOfDay(startTime!)
                                  : 'Start Time',
                          isPlaceholder: startTime == null,
                          onClear:
                              startTime == null
                                  ? null
                                  : () => setState(() {
                                    startTime = null;
                                    errorText = null;
                                  }),
                          onTap: () {
                            myTimePickerAction(
                              theme,
                              context,
                              initialTime: startTime,
                            ).then((value) {
                              if (value != null) {
                                setState(() {
                                  startTime = value;
                                  errorText = null;
                                });
                              }
                            });
                          },
                        ),
                      ),
                      Expanded(
                        child: _datePickerBox(
                          theme: theme,
                          label:
                              endTime != null
                                  ? formatTimeOfDay(endTime!)
                                  : 'End Time',
                          isPlaceholder: endTime == null,
                          onClear:
                              endTime == null
                                  ? null
                                  : () => setState(() {
                                    endTime = null;
                                    errorText = null;
                                  }),
                          onTap: () {
                            myTimePickerAction(
                              theme,
                              context,
                              initialTime: endTime,
                            ).then((value) {
                              if (value != null) {
                                setState(() {
                                  endTime = value;
                                  errorText = null;
                                });
                              }
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  if (errorText != null)
                    Text(
                      errorText!,
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: theme.mobileTexts.b4.fontSize,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

// [initialDate]: the day the picker opens on (defaults to today).
Future<DateTime?> myDatePickerAction(
  ThemeProvider theme,
  BuildContext context, {
  DateTime? initialDate,
}) {
  return showDatePicker(
    confirmText: 'Select',
    builder: (context, child) {
      return Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Colors.orange,
            onPrimary: Colors.white,
            secondary: Colors.orange,
          ),
          datePickerTheme: DatePickerThemeData(
            dividerColor: Colors.grey.shade300,
            headerHeadlineStyle: TextStyle(
              fontSize: theme.mobileTexts.h2.fontSize,
              fontWeight: FontWeight.bold,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadiusGeometry.circular(
                10,
              ),
            ),
            todayForegroundColor: WidgetStatePropertyAll(
              Colors.orange,
            ),
            weekdayStyle: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
            ),
            dayStyle: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
            ),
            confirmButtonStyle: ButtonStyle(
              overlayColor: WidgetStatePropertyAll(
                const Color.fromARGB(35, 255, 254, 254),
              ),
              foregroundColor: WidgetStatePropertyAll(
                Colors.white,
              ),
              backgroundColor: WidgetStatePropertyAll(
                theme.lightModeColor.prColor300,
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius:
                      BorderRadiusGeometry.circular(5),
                ),
              ),
              textStyle: WidgetStatePropertyAll(
                TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  // fontWeight:
                  //     FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            cancelButtonStyle: ButtonStyle(
              foregroundColor: WidgetStatePropertyAll(
                Colors.grey.shade800,
              ),
              backgroundColor: WidgetStatePropertyAll(
                Colors.grey.shade300,
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius:
                      BorderRadiusGeometry.circular(5),
                ),
              ),
              textStyle: WidgetStatePropertyAll(
                TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                ),
              ),
            ),
          ),
        ),
        child: child!,
      );
    },
    context: context,
    initialDate: initialDate,
    firstDate: DateTime(2000, 9, 7, 17, 30),
    lastDate: DateTime(2100, 9, 7, 17, 30),
  );
}

// [initialTime]: where the picker opens (defaults to now, as before).
Future<TimeOfDay?> myTimePickerAction(
  ThemeProvider theme,
  BuildContext context, {
  TimeOfDay? initialTime,
}) {
  return showTimePicker(
    confirmText: 'Select',
    builder: (context, child) {
      return Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Colors.orange,
            onPrimary: Colors.white,
            secondary: Colors.orange,
          ),
          datePickerTheme: DatePickerThemeData(
            dividerColor: Colors.grey.shade300,
            headerHeadlineStyle: TextStyle(
              fontSize: theme.mobileTexts.h2.fontSize,
              fontWeight: FontWeight.bold,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadiusGeometry.circular(
                10,
              ),
            ),
            todayForegroundColor: WidgetStatePropertyAll(
              Colors.orange,
            ),
            weekdayStyle: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
            ),
            dayStyle: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
            ),
            confirmButtonStyle: ButtonStyle(
              overlayColor: WidgetStatePropertyAll(
                const Color.fromARGB(35, 255, 254, 254),
              ),
              foregroundColor: WidgetStatePropertyAll(
                Colors.white,
              ),
              backgroundColor: WidgetStatePropertyAll(
                theme.lightModeColor.prColor300,
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius:
                      BorderRadiusGeometry.circular(5),
                ),
              ),
              textStyle: WidgetStatePropertyAll(
                TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  // fontWeight:
                  //     FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            cancelButtonStyle: ButtonStyle(
              foregroundColor: WidgetStatePropertyAll(
                Colors.grey.shade800,
              ),
              backgroundColor: WidgetStatePropertyAll(
                Colors.grey.shade300,
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius:
                      BorderRadiusGeometry.circular(5),
                ),
              ),
              textStyle: WidgetStatePropertyAll(
                TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                ),
              ),
            ),
          ),
        ),
        child: child!,
      );
    },
    context: context,
    initialTime: initialTime ?? TimeOfDay.now(),
  );
}

class ProductExcelRow {
  final String name;
  final double quantity;
  final double price;

  ProductExcelRow({
    required this.name,
    required this.quantity,
    required this.price,
  });

  Map<String, dynamic> toMap() => {
    'Name': name,
    'Quantity': quantity,
    'Price': price,
  };
}

final products = [
  ProductExcelRow(name: 'Rice', quantity: 20, price: 500),
  ProductExcelRow(name: 'Beans', quantity: 15, price: 350),
  ProductExcelRow(name: 'Oil', quantity: 8, price: 2500),
];

Future<void> generateProductExcel() async {
  try {
    final workbook = Workbook();

    final sheet = workbook.worksheets[0];
    sheet.name = 'Products';

    // Header Row
    for (
      var i = 0;
      i < ExcelProvider().headers(items: products).length;
      i++
    ) {
      sheet
          .getRangeByIndex(1, i + 1)
          .setText(
            ExcelProvider().headers(items: products)[i],
          );
    }

    var row = 2;
    for (var product in products) {
      int column = 1;
      for (var value in ExcelProvider().values(
        item: product,
      )) {
        Range cell = sheet.getRangeByIndex(row, column);
        if (value is num) {
          cell.setNumber(value.toDouble());
        } else {
          cell.setText(value);
        }

        column++;
      }
      row++;
    }

    var footer = ExcelProvider().footerRange(
      items: products,
      sheet: sheet,
    );

    footer.isAutoFitText;

    ExcelProvider().styleHeader(
      items: products,
      sheet: sheet,
    );

    final bytes = workbook.saveAsStream();

    workbook.dispose();

    await ExcelProvider().save(
      bytes: bytes,
      name: 'Inventory Report',
    );
    print('Excel File Saved');
  } catch (e) {
    print('Error Generating Excel File: ${e.toString()}');
  }
}

// class ExcelSaver {
//   ExcelSaver._();

//   static Future<bool> save({
//     required List<int> bytes,
//     required String fileName,
//   }) async {
//     try {
//       if (kIsWeb) {
//         throw UnsupportedError(
//           'Web support will be implemented separately.',
//         );
//       }
//       final Uint8List uint8Bytes = Uint8List.fromList(
//         bytes,
//       );

//       await FileSaver.instance.saveFile(
//         name: 'Stockall Excel',
//         fileExtension: "xlsx",
//         bytes: uint8Bytes,
//         mimeType: MimeType.microsoftExcel,
//       );

//       return true;
//     } catch (e) {
//       debugPrint('Excel save failed: $e');
//       return false;
//     }
//   }
// }

/// Reusable icon for date-picker / clear-date buttons that shows a compact
/// spinner while an async date fetch is running, an X/clear icon when a date
/// filter is active, or a calendar icon otherwise.
class DatePickerActionIcon extends StatelessWidget {
  final bool isLoading;
  final bool hasDate;
  final Color? color;
  final double size;
  final IconData clearIcon;
  final IconData calendarIcon;

  const DatePickerActionIcon({
    super.key,
    required this.isLoading,
    required this.hasDate,
    this.color,
    this.size = 20,
    this.clearIcon = Icons.clear,
    this.calendarIcon = Icons.date_range_outlined,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: color,
        ),
      );
    }
    return Icon(
      hasDate ? clearIcon : calendarIcon,
      size: size,
      color: color,
    );
  }
}
