import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_storage_item_history/storage_item_history.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/storage_page/storage_item_history_page/components/storage_item_history_tile.dart';
import 'package:stockall/pages/products/storage_page/storage_item_history_page/item_history_page.dart';

class SubStaffStorageHistorySection extends StatelessWidget {
  final String subStaffUuid;
  const SubStaffStorageHistorySection({
    super.key,
    required this.subStaffUuid,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final today = resolveBusinessDate(DateTime.now());
    final sevenDaysAgo = today.subtract(const Duration(days: 6));
    final windowStart = fourAm(sevenDaysAgo);
    final windowEnd = fourAmNextDay(today);

    final List<StorageItemHistory> allHistories =
        returnStorageItemHistoryProvider(context: context)
            .storageItemHistories
            .where((item) {
              if (item.salesStaffUuid != subStaffUuid) return false;
              final created = item.createdAt;
              if (created == null) return false;
              return !created.isBefore(windowStart) &&
                  created.isBefore(windowEnd);
            })
            .toList()
          ..sort(
            (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
              a.createdAt ?? DateTime(0),
            ),
          );

    final recentHistories =
        allHistories.length > 10
            ? allHistories.sublist(0, 10)
            : allHistories;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(
        vertical: 25,
        horizontal: 10,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(
            color: Color.fromARGB(26, 0, 0, 0),
            blurRadius: 10,
          ),
        ],
        color: Colors.white,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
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
                        Icons.inventory_2_outlined,
                      ),
                    ),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                            'Storage Item Histories'.toUpperCase(),
                          ),
                          Text(
                            'Recent 10 (Last 7 Days)',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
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
                        builder: (context) {
                          return StorageItemHistoryPage(
                            fromItemDetails: false,
                            subStaffUuid: subStaffUuid,
                          );
                        },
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
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                          ),
                          'View More',
                        ),
                        const Icon(
                          size: 14,
                          Icons.arrow_forward_ios_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Divider(color: Colors.grey.shade300, height: 25),
          if (recentHistories.isEmpty)
            Center(
              child: EmptyWidgetDisplayOnly(
                title: 'Empty List',
                subText:
                    'No Storage Item Histories found in the last 7 days.',
                theme: theme,
                height: 15,
                icon: Icons.clear,
              ),
            )
          else
            Column(
              spacing: 5,
              children:
                  recentHistories
                      .map(
                        (item) => Material(
                          type: MaterialType.transparency,
                          child: StorageItemHistoryTile(
                            itemHistory: item,
                            fromDetails: false,
                          ),
                        ),
                      )
                      .toList(),
            ),
        ],
      ),
    );
  }
}
