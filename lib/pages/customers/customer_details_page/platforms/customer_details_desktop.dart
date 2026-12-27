import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/customers/customer_account_transactions_page/customer_transactions_page.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_account_details_section_widget.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_bookings_section.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_services_section.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_details_section_widget.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_invoices_section.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_orders_section.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_print_record_button.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_sales_section.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_transactions_section.dart';
import 'package:stockall/pages/invoices/invoice_list/invoice_list_page.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/orders/order_list/order_list_page.dart';
import 'package:stockall/pages/report/customer_report/customer_report_table/components/customer_report_table_view.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/sales/total_sales/total_sales_page.dart';

class CustomerDetailsDesktop extends StatefulWidget {
  final String customerUuid;
  const CustomerDetailsDesktop({
    super.key,
    required this.customerUuid,
  });

  @override
  State<CustomerDetailsDesktop> createState() =>
      _CustomerDetailsDesktopState();
}

class _CustomerDetailsDesktopState
    extends State<CustomerDetailsDesktop> {
  bool isDeleting = false;
  DateTime? _singleDate;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  bool _isDateLoading = false;

  Future<void> _fetchCustomerPeriod(ReceiptsReportPeriod period) async {
    if (!mounted) return;
    setState(() => _isDateLoading = true);
    try {
      await CustomerReportEnv.live().loadWithPeriod(
        context,
        refreshFromStore: true,
        period: period,
      );
    } catch (_) {
      // Keep local records if network fetch fails.
    } finally {
      if (mounted) {
        setState(() => _isDateLoading = false);
      }
    }
  }

  bool get _hasDateFilter =>
      _singleDate != null || _rangeStart != null;
  DateTime? get _filterStart => _singleDate ?? _rangeStart;
  DateTime? get _filterEnd =>
      _singleDate ?? _rangeEnd ?? _rangeStart;

  ReceiptsReportPeriod? get _selectedPeriod {
    if (_singleDate != null) {
      return ReceiptsReportPeriod.day(_singleDate!);
    }
    if (_rangeStart != null) {
      return ReceiptsReportPeriod.range(
        _rangeStart!,
        _rangeEnd ?? _rangeStart!,
      );
    }
    return null;
  }

  String _dateLabel() {
    if (_singleDate != null) {
      return formatDateTime(_singleDate!);
    }
    if (_rangeStart != null) {
      final end = _rangeEnd ?? _rangeStart!;
      return '${formatDateTime(_rangeStart!)} - ${formatDateTime(end)}';
    }
    return 'Select Date';
  }
  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    TempCustomersClass? customer;
    List<TempCustomersClass> customerList =
        returnCustomers(context).customers
            .where(
              (item) => item.uuid == widget.customerUuid,
            )
            .toList();
    customer =
        customerList.isNotEmpty ? customerList.first : null;

    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 30,
              vertical: 20,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Colors.grey.shade200,
                ),
              ),
              color: Colors.white,
            ),
            child: Row(
              mainAxisAlignment:
                  MainAxisAlignment.spaceBetween,
              spacing: 10,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      onTap: () {
                        Navigator.pop(context);
                      },
                      borderRadius: BorderRadius.circular(
                        30,
                      ),
                      child: Container(
                        padding: EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.grey.shade200,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          size: 18,
                          color: Colors.grey.shade700,
                          Icons.arrow_back_ios_new_outlined,
                        ),
                      ),
                    ),
                    Text(
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                      'Customer Details',
                    ),
                  ],
                ),
                Row(
                  spacing: 5,
                  children: [
                    ActionButtonSmall(
                      isLoading: isDeleting,
                      action: () {
                        if (customer != null &&
                            isDeleting == false) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) {
                                return TotalSalesPage(
                                  customerUuid:
                                      widget.customerUuid,
                                );
                              },
                            ),
                          );
                        }
                      },
                      text: 'Sales',
                      textColor: Colors.grey.shade500,
                      icon: Icon(
                        size: 14,
                        color: Colors.grey.shade500,
                        Icons.arrow_forward_ios_rounded,
                      ),
                    ),
                    ActionButtonSmall(
                      isLoading: isDeleting,
                      action: () {
                        if (customer != null &&
                            isDeleting == false) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) {
                                return InvoiceListPage(
                                  customerUuid:
                                      widget.customerUuid,
                                );
                              },
                            ),
                          );
                        }
                      },
                      text: 'Invoices',
                      textColor: Colors.grey.shade500,
                      icon: Icon(
                        size: 14,
                        color: Colors.grey.shade500,
                        Icons.arrow_forward_ios_rounded,
                      ),
                    ),
                    ActionButtonSmall(
                      isLoading: isDeleting,
                      action: () {
                        if (customer != null &&
                            isDeleting == false) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) {
                                return OrderListPage(
                                  customerUuid:
                                      widget.customerUuid,
                                );
                              },
                            ),
                          );
                        }
                      },
                      text: 'Orders',
                      textColor: Colors.grey.shade500,
                      icon: Icon(
                        size: 14,
                        color: Colors.grey.shade500,
                        Icons.arrow_forward_ios_rounded,
                      ),
                    ),
                    Visibility(
                      visible:
                          authorization(
                            authorized:
                                Authorizations()
                                    .viewCustomersAccount,
                          ) &&
                          showAccountOrReward(),
                      child: ActionButtonSmall(
                        isLoading: isDeleting,
                        action: () {
                          if (customer != null &&
                              isDeleting == false) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) {
                                  return CustomerTransactionsPage(
                                    customerUuid:
                                        widget.customerUuid,
                                  );
                                },
                              ),
                            );
                          }
                        },
                        text: 'Transactions',
                        textColor: Colors.grey.shade500,
                        icon: Icon(
                          size: 14,
                          color: Colors.grey.shade500,
                          Icons.arrow_forward_ios_rounded,
                        ),
                      ),
                    ),
                    ActionButtonSmall(
                      isLoading: isDeleting || _isDateLoading,
                      action: () {
                        if (_isDateLoading) return;
                        if (_hasDateFilter) {
                          setState(() {
                            _singleDate = null;
                            _rangeStart = null;
                            _rangeEnd = null;
                          });
                        } else {
                          mainDatePicker(
                            context: context,
                            theme: theme,
                            singleDate: (date) {
                              if (date != null) {
                                setState(() {
                                  _singleDate = date;
                                  _rangeStart = null;
                                  _rangeEnd = null;
                                });
                                _fetchCustomerPeriod(
                                  ReceiptsReportPeriod.day(date),
                                );
                              }
                            },
                            rangeDate: (firstDate, lastDate) {
                              if (firstDate != null) {
                                final end = lastDate ?? DateTime.now();
                                setState(() {
                                  _singleDate = null;
                                  _rangeStart = firstDate;
                                  _rangeEnd = end;
                                });
                                _fetchCustomerPeriod(
                                  ReceiptsReportPeriod.range(firstDate, end),
                                );
                              }
                            },
                          );
                        }
                      },
                      text:
                          _isDateLoading
                              ? 'Loading...'
                              : _hasDateFilter
                                  ? 'Clear (${_dateLabel()})'
                                  : 'Select Date',
                      textColor:
                          _hasDateFilter
                              ? theme
                                  .lightModeColor
                                  .secColor200
                              : Colors.grey.shade600,
                      icon: Icon(
                        size: 14,
                        color:
                            _hasDateFilter
                                ? theme
                                    .lightModeColor
                                    .secColor200
                                : Colors.grey.shade500,
                        _hasDateFilter
                            ? Icons.close
                            : Icons.calendar_today_outlined,
                      ),
                    ),
                    if (customer != null)
                      CustomerPrintRecordButton(
                        customer: customer,
                        period: _selectedPeriod,
                      ),
                    Visibility(
                      visible: authorization(
                        authorized:
                            Authorizations().deleteCustomer,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(
                          right: 20.0,
                        ),
                        child: ActionButtonSmall(
                          isLoading: isDeleting,
                          action: () {
                            if (customer != null &&
                                isDeleting == false) {
                              showDialog(
                                context: context,
                                builder: (confirmDialog) {
                                  return ConfirmationAlert(
                                    theme: theme,
                                    message:
                                        'You are about to delete this Customer, are you sure you want to proceed?',
                                    title:
                                        'Delete Customer?',
                                    action: () async {
                                      Navigator.of(
                                        confirmDialog,
                                      ).pop();
                                      setState(() {
                                        isDeleting = true;
                                      });
                                      returnCustomers(
                                        context,
                                        listen: false,
                                      ).deleteCustomerMain(
                                        customer!,
                                      );
                                      await Future.delayed(
                                        Duration(
                                          microseconds: 500,
                                        ),
                                        () {},
                                      );
                                      if (context.mounted) {
                                        Navigator.of(
                                          context,
                                        ).pop();
                                      }
                                      setState(() {
                                        isDeleting = false;
                                      });
                                    },
                                  );
                                },
                              );
                            }
                          },
                          text: 'Delete',
                          textColor: Colors.red.shade300,
                          icon: Icon(
                            size: 16,
                            color: Colors.red.shade300,
                            Icons.delete,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (customer == null) {
                  return Center(
                    child: returnCompProvider(
                      context,
                    ).showLoader(
                      message: 'Customer Not Found',
                    ),
                  );
                } else {
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      showAccountOrReward() ? 10.0 : 50,
                      0,
                      showAccountOrReward() ? 10.0 : 50,
                      30,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: 300,
                            ),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 10.0,
                                  ),
                              child: Row(
                                crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,
                                children: [
                                  Expanded(
                                    flex: 7,
                                    child:
                                        CustomerDetailsSectionWidget(
                                          customer:
                                              customer,
                                        ),
                                  ),
                                  Visibility(
                                    visible:
                                        authorization(
                                          authorized:
                                              Authorizations()
                                                  .viewCustomersAccount,
                                        ) &&
                                        showAccountOrReward(),
                                    child: Expanded(
                                      flex: 4,
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 10,
                                          ),
                                          Expanded(
                                            child: CustomerAccountDetailsSectionWidget(
                                              customer:
                                                  customer,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 10.0,
                                ),
                            child: Row(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child:
                                      CustomerSalesSection(
                                        customerUuid:
                                            customer.uuid ??
                                            '',
                                        startDate:
                                            _filterStart,
                                        endDate: _filterEnd,
                                      ),
                                ),
                                Visibility(
                                  visible:
                                      authorization(
                                        authorized:
                                            Authorizations()
                                                .viewCustomersAccount,
                                      ) &&
                                      showAccountOrReward(),
                                  child: Expanded(
                                    child: Row(
                                      children: [
                                        SizedBox(width: 10),
                                        Expanded(
                                          child: CustomerTransactionsSection(
                                            customerUuid:
                                                customer
                                                    .uuid ??
                                                '',
                                            startDate:
                                                _filterStart,
                                            endDate:
                                                _filterEnd,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 10.0,
                                ),
                            child: Row(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child:
                                      CustomerInvoicesSection(
                                        customer: customer,
                                        startDate:
                                            _filterStart,
                                        endDate: _filterEnd,
                                      ),
                                ),
                                Expanded(
                                  child: Row(
                                    children: [
                                      SizedBox(width: 10),
                                      Expanded(
                                        child:
                                            CustomerOrdersSection(
                                              customer:
                                                  customer,
                                              startDate:
                                                  _filterStart,
                                              endDate:
                                                  _filterEnd,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Room bookings (Manage Hotel on), full width.
                          if (returnShopProvider(
                            context: context,
                          ).isHotelOn())
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 10.0,
                                  ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child:
                                        CustomerBookingsSection(
                                          customer: customer,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          // Service records (Manage Services on), full width.
                          if (returnServicesProvider(
                            context: context,
                          ).getIsService())
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 10.0,
                                  ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child:
                                        CustomerServicesSection(
                                          customer: customer,
                                          startDate:
                                              _filterStart,
                                          endDate: _filterEnd,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          SizedBox(height: 30),
                        ],
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  bool showAccountOrReward() {
    return returnShopProvider(
              context: context,
            ).userShop()?.manageCustomerAccount ==
            true ||
        returnShopProvider(
              context: context,
            ).userShop()?.manageCustomerReward ==
            true;
  }
}
