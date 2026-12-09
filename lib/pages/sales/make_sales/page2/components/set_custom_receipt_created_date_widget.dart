import 'package:flutter/material.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

class SetCustomReceiptCreatedDateWidget
    extends StatelessWidget {
  final DateTime? customDate;
  final TimeOfDay? timeOfDay;
  final ValueChanged<DateTime?>? onDateChanged;
  final ValueChanged<TimeOfDay?>? onTimeChanged;
  const SetCustomReceiptCreatedDateWidget({
    super.key,
    this.customDate,
    this.timeOfDay,
    this.onDateChanged,
    this.onTimeChanged,
  });

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Visibility(
      visible: authorization(
        authorized:
            Authorizations().setCustomReceiptCreatedDate,
      ),
      child: Column(
        children: [
          Divider(color: Colors.grey.shade300),
          SizedBox(height: 10),
          Row(
            spacing: 5,
            children: [
              Expanded(
                child: Builder(
                  builder: (context) {
                    final activeDate =
                        onDateChanged != null
                            ? customDate
                            : returnSalesProviderContext(
                              context,
                            ).currentCart().customDate;
                    if (activeDate == null) {
                      return Material(
                        color: Colors.transparent,
                        child: Ink(
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(5),
                            border: Border.all(
                              color: Colors.grey.shade400,
                              width: 1,
                            ),
                          ),
                          child: InkWell(
                            mouseCursor:
                                SystemMouseCursors.click,
                            onTap: () async {
                              var date =
                                  await myDatePickerAction(
                                    theme,
                                    context,
                                  );
                              if (onDateChanged != null) {
                                onDateChanged!(date);
                              } else {
                                returnSalesProvider()
                                    .updateReceiptCreatedDate(
                                      createdDate: date,
                                    );
                              }
                            },
                            borderRadius:
                                BorderRadius.circular(5),
                            child: Container(
                              padding: EdgeInsets.only(
                                left: 10,
                                right: 5,
                                bottom: 6,
                                top: 6,
                              ),

                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment
                                        .spaceBetween,
                                children: [
                                  Text(
                                    style: TextStyle(
                                      color:
                                          Colors
                                              .grey
                                              .shade700,
                                      fontWeight:
                                          FontWeight.bold,
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                    ),
                                    'Custom Date',
                                  ),
                                  Icon(
                                    color: Colors.orange,
                                    size: 20,
                                    Icons.date_range,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    } else {
                      return Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(5),
                          color: Colors.grey.shade200,
                        ),
                        child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment
                                  .spaceBetween,
                          children: [
                            Row(
                              spacing: 5,
                              children: [
                                Icon(
                                  size: 20,
                                  Icons.date_range_outlined,
                                ),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .start,
                                  children: [
                                    Text(
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b3
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.bold,
                                      ),
                                      formatDateTime(
                                        activeDate,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Visibility(
                              visible: true,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  mouseCursor:
                                      SystemMouseCursors
                                          .click,
                                  borderRadius:
                                      BorderRadius.circular(
                                        5,
                                      ),
                                  onTap: () {
                                    if (onDateChanged != null) {
                                      onDateChanged!(null);
                                    } else {
                                      returnSalesProvider()
                                          .updateReceiptCreatedDate();
                                    }
                                  },
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 6.0,
                                          vertical: 5,
                                        ),
                                    child: Icon(
                                      size: 20,
                                      Icons.clear,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final activeTime =
                        onTimeChanged != null
                            ? timeOfDay
                            : returnSalesProviderContext(
                              context,
                            ).currentCart().timeOfDay;
                    if (activeTime == null) {
                      return Material(
                        color: Colors.transparent,
                        child: Ink(
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(5),
                            border: Border.all(
                              color: Colors.grey.shade400,
                              width: 1,
                            ),
                          ),
                          child: InkWell(
                            mouseCursor:
                                SystemMouseCursors.click,
                            onTap: () async {
                              var date =
                                  await myTimePickerAction(
                                    theme,
                                    context,
                                  );
                              if (onTimeChanged != null) {
                                onTimeChanged!(date);
                              } else {
                                returnSalesProvider()
                                    .updateReceiptCreatedTime(
                                      timeOfDay: date,
                                    );
                              }
                            },
                            borderRadius:
                                BorderRadius.circular(5),
                            child: Container(
                              padding: EdgeInsets.only(
                                left: 10,
                                right: 5,
                                bottom: 6,
                                top: 6,
                              ),

                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment
                                        .spaceBetween,
                                children: [
                                  Text(
                                    style: TextStyle(
                                      color:
                                          Colors
                                              .grey
                                              .shade700,
                                      fontWeight:
                                          FontWeight.bold,
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                    ),
                                    'Custom Time',
                                  ),
                                  Icon(
                                    color: Colors.orange,
                                    size: 20,
                                    Icons.access_time,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    } else {
                      return Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(5),
                          color: Colors.grey.shade200,
                        ),
                        child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment
                                  .spaceBetween,
                          children: [
                            Row(
                              spacing: 5,
                              children: [
                                Icon(
                                  size: 18,
                                  Icons.access_time,
                                ),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .start,
                                  children: [
                                    // Text(
                                    //   style: TextStyle(
                                    //     fontSize:
                                    //         theme
                                    //             .mobileTexts
                                    //             .b4
                                    //             .fontSize,
                                    //   ),
                                    //   'Custom Created Date:',
                                    // ),
                                    // SizedBox(height: 2),
                                    Text(
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b3
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.bold,
                                      ),
                                      formatTimeOfDay(
                                        activeTime,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Visibility(
                              visible: true,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  mouseCursor:
                                      SystemMouseCursors
                                          .click,
                                  borderRadius:
                                      BorderRadius.circular(
                                        5,
                                      ),
                                  onTap: () {
                                    if (onTimeChanged != null) {
                                      onTimeChanged!(null);
                                    } else {
                                      returnSalesProvider()
                                          .updateReceiptCreatedTime();
                                    }
                                  },
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 10.0,
                                          vertical: 5,
                                        ),
                                    child: Icon(
                                      size: 20,
                                      Icons.clear,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
        ],
      ),
    );
  }
}
