import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/excel_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import 'package:syncfusion_flutter_xlsio/xlsio.dart'
    show Workbook, Range;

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
            'Select to view A Single Date or A Date Range',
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
            MainButtonP(
              themeProvider: theme,
              action: () {
                Navigator.of(dateContext).pop();
                myDatePickerAction(theme, context).then((
                  value,
                ) {
                  value != null
                      ? singleDate != null
                          ? singleDate(value)
                          : {}
                      : {};
                });
              },
              text: 'Select Single Day',
            ),
            MainButtonTransparent(
              themeProvider: theme,
              constraints: BoxConstraints(),
              text: 'Select Range',
              action: () {
                Navigator.of(dateContext).pop();
                showDialog(
                  context: context,
                  builder: (rangeDialog) {
                    DateTime? firstDate;
                    DateTime? lastDate;
                    return StatefulBuilder(
                      builder: (context, setState) {
                        return DialogTemplate(
                          theme: theme,
                          actionButtonText: 'Confirm',
                          message:
                              'Select Beginning and end date of Range.',
                          title: 'Select Range',
                          action: () {
                            if (firstDate != null) {
                              rangeDate != null
                                  ? rangeDate(
                                    firstDate,
                                    lastDate?.add(
                                      Duration(
                                        hours: 23,
                                        minutes: 59,
                                        seconds: 59,
                                      ),
                                    ),
                                  )
                                  : {};
                              Navigator.of(
                                rangeDialog,
                              ).pop();
                            }
                          },
                          topRightWidget: IconButton(
                            mouseCursor:
                                SystemMouseCursors.click,
                            onPressed: () {
                              Navigator.of(
                                rangeDialog,
                              ).pop();
                            },
                            icon: Icon(
                              size: 20,
                              Icons.clear,
                            ),
                          ),
                          widget: Padding(
                            padding: const EdgeInsets.only(
                              top: 15.0,
                            ),
                            child: Row(
                              spacing: 10,
                              mainAxisSize:
                                  MainAxisSize.min,
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Material(
                                    color:
                                        Colors.transparent,
                                    child: InkWell(
                                      mouseCursor:
                                          SystemMouseCursors
                                              .click,
                                      borderRadius:
                                          BorderRadius.circular(
                                            5,
                                          ),
                                      onTap: () {
                                        myDatePickerAction(
                                          theme,
                                          context,
                                        ).then((value) {
                                          setState(() {
                                            firstDate =
                                                value;
                                          });
                                        });
                                      },
                                      child: Container(
                                        height: 45,
                                        alignment: Alignment.center,
                                        padding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(
                                                5,
                                              ),
                                          border: Border.all(
                                            color:
                                                Colors
                                                    .grey
                                                    .shade300,
                                          ),
                                        ),
                                        child: Text(
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b2
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .bold,
                                          ),
                                          firstDate !=
                                                  null
                                              ? formatDateTime(
                                                firstDate!,
                                              )
                                              : 'Start',
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Material(
                                    color:
                                        Colors.transparent,
                                    child: InkWell(
                                      mouseCursor:
                                          SystemMouseCursors
                                              .click,
                                      borderRadius:
                                          BorderRadius.circular(
                                            5,
                                          ),
                                      onTap: () {
                                        myDatePickerAction(
                                          theme,
                                          context,
                                        ).then((value) {
                                          setState(() {
                                            lastDate =
                                                value;
                                          });
                                        });
                                      },
                                      child: Container(
                                        height: 45,
                                        alignment: Alignment.center,
                                        padding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(
                                                5,
                                              ),
                                          border: Border.all(
                                            color:
                                                Colors
                                                    .grey
                                                    .shade300,
                                          ),
                                        ),
                                        child: Text(
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b2
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .bold,
                                          ),
                                          lastDate != null
                                              ? formatDateTime(
                                                lastDate!,
                                              )
                                              : 'End',
                                        ),
                                      ),
                                    ),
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
              },
            ),
          ],
        ),
      );
    },
  );
}

Future<DateTime?> myDatePickerAction(
  ThemeProvider theme,
  BuildContext context,
) {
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
