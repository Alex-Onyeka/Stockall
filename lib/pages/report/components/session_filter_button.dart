import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

/// Filter pill that lets users filter any report by a Business Session.
/// Hidden automatically when Business Open & Close is disabled.
class SessionFilterButton extends StatelessWidget {
  final BusinessSession? selectedSession;
  final ValueChanged<BusinessSession?> onChanged;
  final DateTime? initialDate;

  const SessionFilterButton({
    super.key,
    required this.selectedSession,
    required this.onChanged,
    this.initialDate,
  });

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShopProvider>().userShop();
    if (shop == null || !shop.isBusinessSessionsEnabled) {
      return const SizedBox.shrink();
    }

    final theme = returnTheme(context, listen: false);
    final isFiltered = selectedSession != null;
    String sessionTimeLabel(BusinessSession s) {
      final local = s.openedAt.toLocal();
      final now = DateTime.now();
      final isToday =
          local.year == now.year &&
          local.month == now.month &&
          local.day == now.day;
      return isToday
          ? DateFormat('h:mm a').format(local)
          : DateFormat('MMM d, h:mm a').format(local);
    }

    final label =
        isFiltered
            ? '${sessionScopeDisplayName(departmentUuid: selectedSession!.departmentUuid, departmentName: selectedSession!.departmentName, manageDepartments: shop.manageDepartments)} • ${sessionTimeLabel(selectedSession!)}'
            : 'Session: All';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          final picked = await showDialog<
            ({bool cleared, BusinessSession? session})
          >(
            context: context,
            builder:
                (_) => _SessionPickerDialog(
                  initialDate:
                      selectedSession?.openedAt.toLocal() ??
                      initialDate ??
                      DateTime.now(),
                  initialSelectedUuid:
                      selectedSession?.uuid,
                ),
          );
          if (picked != null) {
            onChanged(
              picked.cleared ? null : picked.session,
            );
          }
        },
        borderRadius: BorderRadius.circular(5),
        mouseCursor: SystemMouseCursors.click,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
          decoration: BoxDecoration(
            color:
                isFiltered
                    ? theme.lightModeColor.prColor300
                        .withValues(alpha: 0.10)
                    : Colors.white,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color:
                  isFiltered
                      ? theme.lightModeColor.prColor300
                      : Colors.grey.shade300,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.timelapse_rounded,
                size: 15,
                color:
                    isFiltered
                        ? theme.lightModeColor.prColor300
                        : Colors.grey.shade700,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.bold,
                  color:
                      isFiltered
                          ? theme.lightModeColor.prColor300
                          : Colors.black87,
                ),
              ),
              if (isFiltered) ...[
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => onChanged(null),
                  child: Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: theme.lightModeColor.prColor300,
                  ),
                ),
              ] else ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down,
                  size: 18,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionPickerDialog extends StatefulWidget {
  final DateTime initialDate;
  final String? initialSelectedUuid;

  const _SessionPickerDialog({
    required this.initialDate,
    this.initialSelectedUuid,
  });

  @override
  State<_SessionPickerDialog> createState() =>
      _SessionPickerDialogState();
}

class _SessionPickerDialogState
    extends State<_SessionPickerDialog> {
  late DateTime _startDate;
  late DateTime _endDate;
  String? _deptFilter;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _endDate = today;
    _startDate = today.subtract(const Duration(days: 6));
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _fetchForRange(),
    );
  }

  Future<void> _fetchForRange({
    bool forceRefresh = false,
  }) async {
    final sid = returnShopProvider().userShop()?.shopId;
    if (sid != null) {
      await returnBusinessSessionProviderSingle()
          .loadSessionsForDateRange(
            sid,
            startDate: _startDate,
            endDate: _endDate,
            forceRefresh: forceRefresh,
          );
    }
  }

  String _dateRangeLabel() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sevenDaysAgo = today.subtract(
      const Duration(days: 6),
    );
    if (_startDate == sevenDaysAgo && _endDate == today) {
      return 'Last 7 Days';
    }
    if (_startDate == today && _endDate == today) {
      return 'Today';
    }
    if (_startDate == _endDate) {
      return DateFormat('MMM d, yyyy').format(_startDate);
    }
    return '${DateFormat('MMM d').format(_startDate)} – ${DateFormat('MMM d, yyyy').format(_endDate)}';
  }

  void _pickDate() {
    final theme = returnTheme(context, listen: false);
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        final d = DateTime(date.year, date.month, date.day);
        setState(() {
          _startDate = d;
          _endDate = d;
        });
        _fetchForRange();
      },
      rangeDate: (start, end) {
        if (start == null || end == null || !mounted)
          return;
        setState(() {
          _startDate = DateTime(
            start.year,
            start.month,
            start.day,
          );
          _endDate = DateTime(end.year, end.month, end.day);
        });
        _fetchForRange();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shop = context.watch<ShopProvider>().userShop();
    final sessionProvider =
        context.watch<BusinessSessionProvider>();
    final deptProvider =
        context.watch<DepartmentProvider>();
    final manageDepts = shop?.manageDepartments == true;

    final accessibleDepts =
        deptProvider.departments
            .where(
              (d) => canUserAccessSessionDepartment(d.uuid),
            )
            .toList();
    final canSeeMain = canUserAccessSessionDepartment(null);

    final sessions =
        sessionProvider
            .sessionsForDateRange(_startDate, _endDate)
            .where(
              (s) => canUserAccessSessionDepartment(
                s.departmentUuid,
              ),
            )
            .where((s) {
              if (_deptFilter == null) return true;
              if (_deptFilter == '__MAIN__') {
                return s.departmentUuid == null ||
                    s.departmentUuid!.isEmpty;
              }
              return s.departmentUuid == _deptFilter;
            })
            .toList();

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 24,
      ),
      backgroundColor: Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 520,
          maxHeight: 580,
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(
                16,
                12,
                10,
                12,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: Colors.grey.shade200,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timelapse_rounded,
                    size: 20,
                    color: theme.lightModeColor.prColor300,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Select Business Session',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize:
                            theme.mobileTexts.b2.fontSize,
                      ),
                    ),
                  ),
                  if (sessionProvider.isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                      ),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      ),
                    )
                  else
                    IconButton(
                      tooltip: 'Refresh',
                      icon: const Icon(
                        Icons.refresh_rounded,
                      ),
                      onPressed:
                          () => _fetchForRange(
                            forceRefresh: true,
                          ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed:
                        () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                14,
                10,
                14,
                6,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(
                        5,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                              BorderRadius.circular(5),
                          border: Border.all(
                            color: Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 14,
                              color:
                                  theme
                                      .lightModeColor
                                      .prColor300,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _dateRangeLabel(),
                                overflow:
                                    TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight:
                                      FontWeight.bold,
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (manageDepts &&
                      accessibleDepts.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: PopupMenuButton<String?>(
                        color: Colors.white,
                        itemBuilder:
                            (_) => [
                              PopupMenuItem<String?>(
                                onTap:
                                    () => setState(
                                      () =>
                                          _deptFilter =
                                              null,
                                    ),
                                child: const Text(
                                  'All Departments',
                                ),
                              ),
                              if (canSeeMain)
                                PopupMenuItem<String?>(
                                  onTap:
                                      () => setState(
                                        () =>
                                            _deptFilter =
                                                '__MAIN__',
                                      ),
                                  child: Text(
                                    sessionScopeDisplayName(
                                      manageDepartments:
                                          manageDepts,
                                    ),
                                  ),
                                ),
                              ...accessibleDepts.map(
                                (
                                  d,
                                ) => PopupMenuItem<String?>(
                                  onTap:
                                      () => setState(
                                        () =>
                                            _deptFilter =
                                                d.uuid,
                                      ),
                                  child: Text(d.name),
                                ),
                              ),
                            ],
                        child: Container(
                          padding:
                              const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                                BorderRadius.circular(5),
                            border: Border.all(
                              color: Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _deptFilter == null
                                      ? 'Dept: All'
                                      : (_deptFilter ==
                                              '__MAIN__'
                                          ? sessionScopeDisplayName(
                                            manageDepartments:
                                                manageDepts,
                                          )
                                          : accessibleDepts
                                                  .where(
                                                    (d) =>
                                                        d.uuid ==
                                                        _deptFilter,
                                                  )
                                                  .map(
                                                    (d) =>
                                                        d.name,
                                                  )
                                                  .firstOrNull ??
                                              'All'),
                                  maxLines: 1,
                                  overflow:
                                      TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight:
                                        FontWeight.bold,
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              child: InkWell(
                onTap:
                    () => Navigator.of(
                      context,
                    ).pop((cleared: true, session: null)),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.grey.shade300,
                    ),
                  ),
                  child: Text(
                    'All Sessions (Clear Session Filter)',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                      color:
                          theme.lightModeColor.prColor300,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child:
                  sessions.isEmpty
                      ? Center(
                        child: Text(
                          sessionProvider.isLoading
                              ? 'Loading sessions...'
                              : 'No sessions found for ${_dateRangeLabel()}.',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      )
                      : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          14,
                          6,
                          14,
                          14,
                        ),
                        itemCount: sessions.length,
                        separatorBuilder:
                            (_, __) =>
                                const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final s = sessions[i];
                          final isSelected =
                              widget.initialSelectedUuid ==
                              s.uuid;
                          final scopeName =
                              sessionScopeDisplayName(
                                departmentUuid:
                                    s.departmentUuid,
                                departmentName:
                                    s.departmentName,
                                manageDepartments:
                                    manageDepts,
                              );
                          return Material(
                            color: Colors.transparent,
                            child: Ink(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(
                                      8,
                                    ),
                                border: Border.all(
                                  color:
                                      isSelected
                                          ? theme
                                              .lightModeColor
                                              .prColor300
                                          : Colors
                                              .grey
                                              .shade300,
                                  width:
                                      isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: InkWell(
                                mouseCursor:
                                    SystemMouseCursors
                                        .click,
                                onTap:
                                    () => Navigator.of(
                                      context,
                                    ).pop((
                                      cleared: false,
                                      session: s,
                                    )),
                                borderRadius:
                                    BorderRadius.circular(
                                      8,
                                    ),
                                child: Container(
                                  padding:
                                      const EdgeInsets.all(
                                        12,
                                      ),

                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment
                                                  .start,
                                          children: [
                                            Text(
                                              scopeName,
                                              style: TextStyle(
                                                fontWeight:
                                                    FontWeight
                                                        .bold,
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b3
                                                        .fontSize,
                                              ),
                                            ),
                                            const SizedBox(
                                              height: 3,
                                            ),
                                            Text(
                                              '${DateFormat('h:mm a').format(s.openedAt.toLocal())} – ${s.closedAt != null ? DateFormat('h:mm a').format(s.closedAt!.toLocal()) : 'Active'} • ${s.openedByName ?? 'Staff'}',
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b4
                                                        .fontSize,
                                                color:
                                                    Colors
                                                        .grey
                                                        .shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                        decoration: BoxDecoration(
                                          color:
                                              s.isOpen
                                                  ? Colors
                                                      .green
                                                      .withValues(
                                                        alpha:
                                                            0.12,
                                                      )
                                                  : Colors
                                                      .grey
                                                      .withValues(
                                                        alpha:
                                                            0.12,
                                                      ),
                                          borderRadius:
                                              BorderRadius.circular(
                                                12,
                                              ),
                                        ),
                                        child: Text(
                                          s.isOpen
                                              ? 'OPEN'
                                              : 'CLOSED',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight:
                                                FontWeight
                                                    .bold,
                                            color:
                                                s.isOpen
                                                    ? Colors
                                                        .green
                                                        .shade800
                                                    : Colors
                                                        .grey
                                                        .shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
            ),
          ],
        ),
      ),
    );
  }
}
