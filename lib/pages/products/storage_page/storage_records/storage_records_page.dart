import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_storage_records/storage_record.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/major/desktop_page_container.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/product_filter_button.dart';
import 'package:stockall/pages/products/storage_page/storage_records/components/create_storage_record_dialog.dart';
import 'package:stockall/pages/products/storage_page/storage_records/storage_record_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

class StorageRecordsPage extends StatefulWidget {
  const StorageRecordsPage({super.key});

  @override
  State<StorageRecordsPage> createState() => _StorageRecordsPageState();
}

class _StorageRecordsPageState extends State<StorageRecordsPage> {
  final TextEditingController _searchController = TextEditingController();
  // 0 = All, 1 = Stock-Out, 2 = Stock-In, 3 = Return
  int _selectedFilter = 0;
  DateTime? _selectedDate;
  DateTime? _rangeStartDate;
  DateTime? _rangeEndDate;

  bool get _hasDateFilter => _selectedDate != null || _rangeStartDate != null;

  void _clearDateFilter() {
    setState(() {
      _selectedDate = null;
      _rangeStartDate = null;
      _rangeEndDate = null;
    });
  }

  String _dateLabel() {
    if (_selectedDate != null) {
      return formatDateWithDay(_selectedDate!);
    }
    if (_rangeStartDate != null) {
      final end = _rangeEndDate ?? DateTime.now();
      return '${formatDateWithDay(_rangeStartDate!)} - ${formatDateWithDay(end)}';
    }
    return 'All Dates';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      returnStorageRecordsProvider().getRecords();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int? get _typeFilter {
    switch (_selectedFilter) {
      case 1:
        return StorageRecordType.stockOut;
      case 2:
        return StorageRecordType.stockIn;
      case 3:
        return StorageRecordType.returnItem;
      default:
        return null;
    }
  }

  List<StorageRecord> _filtered(List<StorageRecord> source) {
    final q = _searchController.text.trim().toLowerCase();
    final typeFilter = _typeFilter;
    return source.where((r) {
      if (typeFilter != null && r.recordType != typeFilter) {
        return false;
      }
      if (_selectedDate != null) {
        final d = r.createdAt;
        if (d.year != _selectedDate!.year ||
            d.month != _selectedDate!.month ||
            d.day != _selectedDate!.day) {
          return false;
        }
      } else if (_rangeStartDate != null) {
        final start = DateTime(
          _rangeStartDate!.year,
          _rangeStartDate!.month,
          _rangeStartDate!.day,
        );
        final rawEnd = _rangeEndDate ?? DateTime.now();
        final end = DateTime(
          rawEnd.year,
          rawEnd.month,
          rawEnd.day,
          23,
          59,
          59,
          999,
        );
        if (r.createdAt.isBefore(start) || r.createdAt.isAfter(end)) {
          return false;
        }
      }
      if (q.isEmpty) return true;
      if (r.shortRef.toLowerCase().contains(q)) return true;
      if ((r.staffName ?? '').toLowerCase().contains(q)) return true;
      if ((r.collectorName ?? '').toLowerCase().contains(q)) return true;
      if ((r.departmentName ?? '').toLowerCase().contains(q)) return true;
      if ((r.comment ?? '').toLowerCase().contains(q)) return true;
      for (final item in r.items) {
        if (item.storageProductName.toLowerCase().contains(q)) return true;
        if ((item.destinationProductName ?? '').toLowerCase().contains(q)) {
          return true;
        }
      }
      return false;
    }).toList();
  }

  Future<void> _openCreateRecord(ThemeProvider theme) async {
    final created = await showCreateStorageRecordDialog(
      context: context,
      theme: theme,
    );
    if (created != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StorageRecordDetailsPage(record: created),
        ),
      );
    }
  }

  void _openDatePicker(ThemeProvider theme) {
    if (_hasDateFilter) {
      _clearDateFilter();
      return;
    }
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        setState(() {
          _selectedDate = date;
          _rangeStartDate = null;
          _rangeEndDate = null;
        });
      },
      rangeDate: (firstDate, lastDate) {
        if (firstDate == null || !mounted) return;
        setState(() {
          _selectedDate = null;
          _rangeStartDate = firstDate;
          _rangeEndDate = lastDate ?? DateTime.now();
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final provider = returnStorageRecordsProvider(context: context);
    final records = _filtered(provider.recordsMain);
    final isDesktop = screenWidth(context) >= mobileScreen;
    final canCreateRecord = authorization(
      authorized: Authorizations().updateStorageItemQuantity,
    );

    final innerScaffold = Scaffold(
      backgroundColor: Colors.white,
      appBar: appBar(
        context: context,
        title: 'Storage Records',
        backAction: () => Navigator.of(context).pop(),
        widget: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(10),
              onTap: () => provider.getRecords(),
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.refresh_rounded, size: 19),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: Visibility(
        visible: canCreateRecord,
        child: FloatingActionButtonMain(
          action: () => _openCreateRecord(theme),
          color: theme.lightModeColor.secColor100,
          text: 'Create Record',
          icon: Icons.receipt_long_outlined,
          theme: theme,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 20.0 : 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            GeneralTextfieldOnly(
              controller: _searchController,
              hint: 'Search by ref, item, staff, department, or note...',
              theme: theme,
              lines: 1,
              autoFocus: false,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            // Filter buttons + Set Date widget (matching Total Sales Page)
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 8,
                      children: [
                        ProductsFilterButton(
                          title: 'All',
                          number: 0,
                          currentSelected: _selectedFilter,
                          theme: theme,
                          action: () => setState(() => _selectedFilter = 0),
                        ),
                        ProductsFilterButton(
                          title: 'Stock-Out',
                          number: 1,
                          currentSelected: _selectedFilter,
                          theme: theme,
                          action: () => setState(() => _selectedFilter = 1),
                        ),
                        ProductsFilterButton(
                          title: 'Stock-In',
                          number: 2,
                          currentSelected: _selectedFilter,
                          theme: theme,
                          action: () => setState(() => _selectedFilter = 2),
                        ),
                        ProductsFilterButton(
                          title: 'Return',
                          number: 3,
                          currentSelected: _selectedFilter,
                          theme: theme,
                          action: () => setState(() => _selectedFilter = 3),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _openDatePicker(theme),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        spacing: 3,
                        children: [
                          if (screenWidth(context) > tabletScreenSmall)
                            Text(
                              _hasDateFilter ? 'Clear' : 'Set Date',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          DatePickerActionIcon(
                            isLoading: provider.isLoading,
                            hasDate: _hasDateFilter,
                            size: 20,
                            color: theme.lightModeColor.secColor100,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_hasDateFilter) ...[
              const SizedBox(height: 6),
              Text(
                _dateLabel(),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (provider.isLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: theme.lightModeColor.prColor300,
                ),
              ),
            Expanded(
              child:
                  records.isEmpty
                      ? Center(
                        child: EmptyWidgetDisplayOnly(
                          title: 'No Storage Records',
                          subText:
                              'Tap Create Record to record a bulk Stock-Out, Stock-In, or Return.',
                          height: 220,
                          theme: theme,
                        ),
                      )
                      : RefreshIndicator(
                        onRefresh: () => provider.getRecords(),
                        color: theme.lightModeColor.prColor300,
                        backgroundColor: Colors.white,
                        child: ListView.builder(
                          padding: const EdgeInsets.only(top: 4, bottom: 100),
                          itemCount: records.length,
                          itemBuilder: (ctx, index) {
                            final record = records[index];
                            return _StorageRecordTile(
                              record: record,
                              theme: theme,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => StorageRecordDetailsPage(
                                          record: record,
                                        ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
            ),
          ],
        ),
      ),
    );

    if (!isDesktop) {
      return innerScaffold;
    }

    // Half the sidebar width of TotalSalesDesktop on both left and right
    // for balanced desktop horizontal padding without sidebars.
    final double sideSpacerWidth =
        screenWidth(context) < tabletScreenSmall
            ? 25
            : (screenWidth(context) > tabletScreenSmall &&
                screenWidth(context) < tabletScreen + 100)
            ? 50
            : 115;

    return Scaffold(
      body: Row(
        spacing: 15,
        children: [
          Container(width: sideSpacerWidth, color: Colors.transparent),
          Expanded(child: DesktopPageContainer(widget: innerScaffold)),
          Container(width: sideSpacerWidth, color: Colors.transparent),
        ],
      ),
    );
  }
}

class _StorageRecordTile extends StatelessWidget {
  final StorageRecord record;
  final ThemeProvider theme;
  final VoidCallback onTap;

  const _StorageRecordTile({
    required this.record,
    required this.theme,
    required this.onTap,
  });

  Color _typeColor(int type) {
    switch (type) {
      case StorageRecordType.stockIn:
        return Colors.green.shade700;
      case StorageRecordType.returnItem:
        return Colors.orange.shade800;
      default:
        return Colors.blue.shade700;
    }
  }

  IconData _typeIcon(int type) {
    switch (type) {
      case StorageRecordType.stockIn:
        return Icons.add_box_outlined;
      case StorageRecordType.returnItem:
        return Icons.assignment_return_outlined;
      default:
        return Icons.outbox_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _typeColor(record.recordType);
    final typeLabel = StorageRecordType.label(record.recordType);
    final firstItemName =
        record.items.isNotEmpty ? record.items.first.storageProductName : '-';
    final extraItems =
        record.items.length > 1 ? ' +${record.items.length - 1} more' : '';
    final staffLabel =
        record.collectorName?.trim().isNotEmpty == true
            ? (record.recordType == StorageRecordType.returnItem
                ? 'Returned By'
                : 'Staff')
            : 'Storekeeper';
    final staffValue =
        record.collectorName?.trim().isNotEmpty == true
            ? record.collectorName!.trim()
            : (record.staffName?.trim().isNotEmpty == true
                ? record.staffName!.trim()
                : '-');

    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: Ink(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(5),
          color: Colors.white,
        ),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top row matching MainReceiptTile
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        spacing: 6,
                        children: [
                          Icon(
                            _typeIcon(record.recordType),
                            size: 16,
                            color: accent,
                          ),
                          Flexible(
                            child: Text(
                              '${formatDateWithDay(record.createdAt)}  |  ${formatTime(record.createdAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              typeLabel,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      spacing: 6,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '#${record.shortRef}',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: Colors.grey,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Inner summary box matching MainReceiptTile
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: const Color.fromARGB(162, 245, 245, 245),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    spacing: 10,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          spacing: 3,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Items',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            Text(
                              '$firstItemName$extraItems',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Column(
                          spacing: 3,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              record.departmentName?.trim().isNotEmpty == true
                                  ? '$staffLabel · ${record.departmentName!.trim()}'
                                  : staffLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            Text(
                              staffValue,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Column(
                          spacing: 3,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${record.items.length} ${record.items.length == 1 ? 'Item' : 'Items'}',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            Text(
                              '${formatLargeNumberDouble(record.totalQuantity)} Qty',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
