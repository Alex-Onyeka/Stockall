import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/components/service_record_badge.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/pages/services/service_records/service_records_page.dart';

/// The customer's service records on Customer Details (when Manage Services is
/// on), mirroring CustomerBookingsSection. When Manage Customers Under
/// Department is turned off, shows all service records for the customer across
/// every department.
class CustomerServicesSection extends StatelessWidget {
  final TempCustomersClass customer;
  final DateTime? startDate;
  final DateTime? endDate;

  const CustomerServicesSection({
    super.key,
    required this.customer,
    this.startDate,
    this.endDate,
  });

  static const int shown = 5;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final uuid = customer.uuid;
    final provider = returnServiceRecordsProvider(context: context);
    final customersByDept =
        returnShopProvider(context: context).userShop()?.customersByDepartment ==
        true;
    final hasRange = startDate != null && endDate != null;

    final source = customersByDept ? provider.records() : provider.recordsMain;
    final matching =
        uuid == null
            ? const <ServiceRecord>[]
            : source.where((r) {
              if (r.customerUuid != uuid) return false;
              if (hasRange) {
                return !r.start.isBefore(fourAm(startDate!)) &&
                    !r.start.isAfter(fourAmNextDay(endDate!));
              }
              return true;
            }).toList()
          ..sort((a, b) => b.start.compareTo(a.start));

    final visible = matching.take(shown).toList();

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(color: Color.fromARGB(26, 0, 0, 0), blurRadius: 10),
        ],
        color: Colors.white,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  spacing: 5,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.grey.shade100,
                      ),
                      child: const Icon(
                        size: 16,
                        Icons.design_services_rounded,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        (hasRange ? 'Services' : 'All Services').toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => ServiceRecordsPage(
                              customerUuid: uuid ?? '',
                              customerName: customer.name,
                            ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    child: Row(
                      spacing: 5,
                      children: [
                        Text(
                          'View All',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                          ),
                        ),
                        const Icon(size: 14, Icons.arrow_forward_ios_rounded),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Divider(color: Colors.grey.shade300, height: 25),
          if (visible.isEmpty)
            Center(
              child: EmptyWidgetDisplayOnly(
                title: 'Empty List',
                subText:
                    hasRange
                        ? 'No Service Records Found for Selected Dates'
                        : 'No Service Records Found',
                theme: theme,
                height: 15,
                icon: Icons.clear,
              ),
            )
          else
            Column(
              spacing: 6,
              children: [
                for (final r in visible)
                  _CustomerServiceTile(
                    record: r,
                    money: provider.moneyOf(r),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => ServiceRecordDetailsPage(
                                recordUuid: r.uuid,
                              ),
                        ),
                      );
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CustomerServiceTile extends StatelessWidget {
  final ServiceRecord record;
  final ServiceRecordMoney money;
  final VoidCallback onTap;

  const _CustomerServiceTile({
    required this.record,
    required this.money,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final badge = serviceRecordBadge(record);
    return Material(
      color: Colors.grey.shade50,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      record.serviceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      formatDateWithTime(record.start),
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4,
                children: [
                  Text(
                    formatMoneyMid(amount: money.total, context: context),
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badge.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      badge.label,
                      style: TextStyle(
                        fontSize: (theme.mobileTexts.b4.fontSize) - 1,
                        fontWeight: FontWeight.w600,
                        color: badge.color,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
