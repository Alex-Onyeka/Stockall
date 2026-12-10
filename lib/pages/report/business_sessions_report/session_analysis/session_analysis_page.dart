import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/business_sessions_report/class/session_report_logic.dart';
import 'package:stockall/providers/theme_provider.dart';

class _SCol<T> {
  final String label;
  final double width;
  final bool alignStart;
  final Widget Function(T item, int index) cell;
  final SessionGroupSortField? sort;

  const _SCol({
    required this.label,
    required this.width,
    required this.cell,
    this.alignStart = false,
    this.sort,
  });
}

/// Session Analysis body modeled after ItemSalesAnalysisView's structure & theme.
class SessionAnalysisView extends StatefulWidget {
  final bool isDesktop;
  final List<SessionReportRow> rows;
  final String periodLabel;
  final bool departmentsEnabled;
  final VoidCallback? onClearFilters;
  final bool hasActiveFilters;
  final ValueChanged<String>? onSelectDepartment;
  final ValueChanged<String>? onSelectStaff;

  const SessionAnalysisView({
    super.key,
    required this.isDesktop,
    required this.rows,
    required this.periodLabel,
    required this.departmentsEnabled,
    this.onClearFilters,
    this.hasActiveFilters = false,
    this.onSelectDepartment,
    this.onSelectStaff,
  });

  @override
  State<SessionAnalysisView> createState() => _SessionAnalysisViewState();
}

class _SessionAnalysisViewState extends State<SessionAnalysisView> {
  SessionGroupSortField _deptSort = SessionGroupSortField.salesRevenue;
  bool _deptAscending = false;
  SessionGroupSortField _staffSort = SessionGroupSortField.salesRevenue;
  bool _staffAscending = false;

  String _money(num v) => formatMoneyBig(amount: v.toDouble(), context: context);
  String _n(num v) => formatLargeNumberDouble(v.toDouble());

  String _compact(double v) {
    if (v.abs() >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v.abs() >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
    return v.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final rows = widget.rows;

    if (rows.isEmpty) {
      return Center(
        child: EmptyWidgetDisplayOnly(
          title: 'No Sessions Found',
          subText:
              widget.hasActiveFilters
                  ? 'No business session matches your filters'
                  : 'No business session recorded for ${widget.periodLabel}',
          theme: theme,
          height: 35,
          icon: Icons.timelapse_rounded,
          altAction: widget.hasActiveFilters ? widget.onClearFilters : null,
          altActionText: widget.hasActiveFilters ? 'Clear all filters' : null,
          altIcon: widget.hasActiveFilters ? Icons.filter_alt_off : null,
        ),
      );
    }

    final totals = SessionReportBuilder.computeTotals(rows);
    final byDate = SessionReportBuilder.buildGroups(rows, SessionGroupBy.date)
      ..sort((a, b) => a.key.compareTo(b.key));
    final byDept = SessionReportBuilder.sortGroups(
      SessionReportBuilder.buildGroups(rows, SessionGroupBy.department),
      field: _deptSort,
      ascending: _deptAscending,
    );
    final byDeptByRev = SessionReportBuilder.sortGroups(
      byDept,
      field: SessionGroupSortField.salesRevenue,
      ascending: false,
    );
    final byStaff = SessionReportBuilder.sortGroups(
      SessionReportBuilder.buildGroups(rows, SessionGroupBy.openedBy),
      field: _staffSort,
      ascending: _staffAscending,
    );
    final byStaffByRev = SessionReportBuilder.sortGroups(
      byStaff,
      field: SessionGroupSortField.salesRevenue,
      ascending: false,
    );
    final byStatus = SessionReportBuilder.buildGroups(
      rows,
      SessionGroupBy.status,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: widget.isDesktop ? 20 : 12,
        vertical: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _statCards(theme, rows, totals),
          _pair([
            _trendCard(theme, byDate),
            _activityCard(theme, byDate),
          ]),
          if (widget.departmentsEnabled && byDeptByRev.isNotEmpty)
            _pair([
              _rankingCard(
                theme,
                title: 'Top 3 Departments',
                groups: byDeptByRev.take(3).toList(),
                nameLabel: 'Department',
                totalRevenue: totals.salesRevenue,
                onTap:
                    widget.onSelectDepartment == null
                        ? null
                        : (g) => widget.onSelectDepartment!(g.key),
              ),
              _rankingCard(
                theme,
                title: 'Least 3 Departments',
                groups: byDeptByRev.reversed.take(3).toList(),
                nameLabel: 'Department',
                totalRevenue: totals.salesRevenue,
                onTap:
                    widget.onSelectDepartment == null
                        ? null
                        : (g) => widget.onSelectDepartment!(g.key),
              ),
            ]),
          if (byStaffByRev.isNotEmpty)
            _pair([
              _rankingCard(
                theme,
                title: 'Top 3 Staff (Opened By)',
                groups: byStaffByRev.take(3).toList(),
                nameLabel: 'Staff',
                totalRevenue: totals.salesRevenue,
                onTap:
                    widget.onSelectStaff == null
                        ? null
                        : (g) => widget.onSelectStaff!(g.key),
              ),
              _rankingCard(
                theme,
                title: 'Least 3 Staff (Opened By)',
                groups: byStaffByRev.reversed.take(3).toList(),
                nameLabel: 'Staff',
                totalRevenue: totals.salesRevenue,
                onTap:
                    widget.onSelectStaff == null
                        ? null
                        : (g) => widget.onSelectStaff!(g.key),
              ),
            ]),
          _statusCard(theme, byStatus, totals.salesRevenue),
          if (widget.departmentsEnabled)
            _groupTableCard(
              theme,
              title: 'Departments Breakdown',
              nameLabel: 'Department',
              groups: byDept,
              totalRevenue: totals.salesRevenue,
              sortField: _deptSort,
              ascending: _deptAscending,
              onSort: (f) {
                setState(() {
                  if (_deptSort == f) {
                    _deptAscending = !_deptAscending;
                  } else {
                    _deptSort = f;
                    _deptAscending = f == SessionGroupSortField.name;
                  }
                });
              },
              onTap:
                  widget.onSelectDepartment == null
                      ? null
                      : (g) => widget.onSelectDepartment!(g.key),
            ),
          _groupTableCard(
            theme,
            title: 'Staff Breakdown (Opened By)',
            nameLabel: 'Staff',
            groups: byStaff,
            totalRevenue: totals.salesRevenue,
            sortField: _staffSort,
            ascending: _staffAscending,
            onSort: (f) {
              setState(() {
                if (_staffSort == f) {
                  _staffAscending = !_staffAscending;
                } else {
                  _staffSort = f;
                  _staffAscending = f == SessionGroupSortField.name;
                }
              });
            },
            onTap:
                widget.onSelectStaff == null
                    ? null
                    : (g) => widget.onSelectStaff!(g.key),
          ),
        ],
      ),
    );
  }

  Widget _pair(List<Widget> children) {
    if (!widget.isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: children,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [for (final c in children) Expanded(child: c)],
    );
  }

  Widget _statCards(
    ThemeProvider theme,
    List<SessionReportRow> rows,
    SessionReportTotals s,
  ) {
    final width =
        widget.isDesktop
            ? ((MediaQuery.of(context).size.width - 40 - 30) / 4).clamp(
              170.0,
              280.0,
            )
            : ((MediaQuery.of(context).size.width - 24 - 10) / 2).clamp(
              130.0,
              400.0,
            );

    final avgRev = rows.isNotEmpty ? s.salesRevenue / rows.length : 0.0;
    final longest =
        rows.isEmpty
            ? Duration.zero
            : rows.map((r) => r.duration).reduce((a, b) => a > b ? a : b);
    final autoOpened =
        rows
            .where(
              (r) =>
                  r.session.openMode != null &&
                  r.session.openMode != BusinessOpenRule.manual,
            )
            .length;
    final autoClosed =
        rows
            .where(
              (r) =>
                  r.session.closeMode != null &&
                  r.session.closeMode != BusinessCloseRule.manual,
            )
            .length;

    Widget stat(
      String label,
      String value, {
      String? sub,
      Color? color,
      IconData icon = Icons.timelapse_rounded,
    }) {
      return Container(
        width: width,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              spacing: 6,
              children: [
                Icon(icon, size: 15, color: theme.lightModeColor.prColor300),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: theme.mobileTexts.b1.fontSize,
                fontWeight: FontWeight.bold,
                color: color ?? Colors.black87,
              ),
            ),
            if (sub != null)
              Text(
                sub,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
              ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        stat(
          'Total Sessions',
          _n(s.sessionsCount),
          sub: '${s.openCount} open • ${s.closedCount} closed',
          icon: Icons.timelapse_rounded,
        ),
        stat(
          'Sales Revenue',
          _money(s.salesRevenue),
          sub: '${_n(s.salesCount)} sales across sessions',
          icon: Icons.payments_rounded,
        ),
        stat(
          'Avg Revenue / Session',
          _money(avgRev),
          sub: 'Per business session',
          icon: Icons.functions_rounded,
        ),
        stat(
          'Total Expenses',
          _money(s.expensesTotal),
          sub: '${_n(s.expensesCount)} expense records',
          color: s.expensesTotal > 0 ? Colors.red.shade700 : null,
          icon: Icons.money_off_rounded,
        ),
        stat(
          'Net Cash Flow',
          _money(s.netCashFlow),
          sub: 'Sales minus expenses',
          color:
              s.netCashFlow >= 0 ? Colors.green.shade700 : Colors.red.shade700,
          icon: Icons.trending_up_rounded,
        ),
        stat(
          'Avg Duration',
          SessionReportBuilder.formatDuration(s.avgDuration),
          sub: 'Longest: ${SessionReportBuilder.formatDuration(longest)}',
          icon: Icons.schedule_rounded,
        ),
        stat(
          'Total Records',
          _n(s.totalRecordsCount),
          sub:
              '${s.invoicesCount} invoices • ${s.purchasesCount} purchases • ${s.bookingsCount} bookings',
          icon: Icons.layers_outlined,
        ),
        stat(
          'Automation',
          '${autoOpened + autoClosed}',
          sub: 'Auto-open: $autoOpened • Auto-close: $autoClosed',
          icon: Icons.auto_mode_rounded,
        ),
      ],
    );
  }

  Widget _card({
    required String title,
    String? subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
            ],
          ),
          child,
        ],
      ),
    );
  }

  Widget _trendCard(ThemeProvider theme, List<SessionGroupRow> byDate) {
    final revenueColor = theme.lightModeColor.prColor300;
    final expenseColor = Colors.red.shade500;
    double maxY = 1;
    for (final p in byDate) {
      maxY = math.max(maxY, math.max(p.salesRevenue, p.expensesTotal));
    }

    LineChartBarData series(
      double Function(SessionGroupRow) yOf,
      Color color,
    ) => LineChartBarData(
      isCurved: true,
      preventCurveOverShooting: true,
      color: color,
      barWidth: 2.5,
      dotData: FlDotData(show: byDate.length <= 15),
      belowBarData: BarAreaData(
        show: true,
        color: color.withValues(alpha: 0.08),
      ),
      spots: [
        for (int i = 0; i < byDate.length; i++)
          FlSpot(i.toDouble(), yOf(byDate[i])),
      ],
    );

    return _card(
      title: 'Revenue vs Expenses Trend',
      subtitle: 'Daily session totals',
      child: SizedBox(
        height: 220,
        child:
            byDate.isEmpty
                ? const Center(child: Text('No trend data'))
                : LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: maxY * 1.15,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine:
                          (_) => FlLine(
                            color: Colors.grey.shade200,
                            strokeWidth: 1,
                          ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 44,
                          getTitlesWidget:
                              (v, _) => Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: Text(
                                  _compact(v),
                                  style: const TextStyle(fontSize: 9),
                                ),
                              ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval:
                              byDate.length > 8
                                  ? (byDate.length / 6).ceilToDouble()
                                  : 1,
                          getTitlesWidget: (v, _) {
                            final i = v.round();
                            if (i < 0 || i >= byDate.length) {
                              return const SizedBox.shrink();
                            }
                            final d = DateTime.tryParse(byDate[i].key);
                            final lbl =
                                d != null
                                    ? DateFormat('MMM d').format(d)
                                    : byDate[i].name;
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                lbl,
                                style: const TextStyle(fontSize: 9),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipColor: (_) => Colors.white,
                        getTooltipItems:
                            (spots) =>
                                spots.map((s) {
                                  final label =
                                      s.barIndex == 0 ? 'Revenue' : 'Expenses';
                                  final idx = s.x.round();
                                  final when =
                                      (idx >= 0 && idx < byDate.length)
                                          ? byDate[idx].name
                                          : '';
                                  return LineTooltipItem(
                                    '$when\n$label: ${_money(s.y)}',
                                    TextStyle(
                                      fontSize: 10,
                                      color: s.bar.color,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  );
                                }).toList(),
                      ),
                    ),
                    lineBarsData: [
                      series((p) => p.salesRevenue, revenueColor),
                      series((p) => p.expensesTotal, expenseColor),
                    ],
                  ),
                ),
      ),
    );
  }

  Widget _activityCard(ThemeProvider theme, List<SessionGroupRow> byDate) {
    final accent = theme.lightModeColor.prColor300;
    double maxY = 1;
    for (final p in byDate) {
      maxY = math.max(maxY, p.sessionsCount.toDouble());
    }
    final barWidth =
        byDate.length > 30 ? 4.0 : (byDate.length > 15 ? 8.0 : 14.0);

    return _card(
      title: 'Session Activity',
      subtitle: 'Sessions opened per day',
      child: SizedBox(
        height: 220,
        child:
            byDate.isEmpty
                ? const Center(child: Text('No activity data'))
                : BarChart(
                  BarChartData(
                    maxY: maxY * 1.2,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine:
                          (_) => FlLine(
                            color: Colors.grey.shade200,
                            strokeWidth: 1,
                          ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 32,
                          getTitlesWidget:
                              (v, _) => Text(
                                v.toInt().toString(),
                                style: const TextStyle(fontSize: 9),
                              ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          getTitlesWidget: (v, _) {
                            final i = v.toInt();
                            if (i < 0 || i >= byDate.length) {
                              return const SizedBox.shrink();
                            }
                            final d = DateTime.tryParse(byDate[i].key);
                            final lbl =
                                d != null
                                    ? DateFormat('MMM d').format(d)
                                    : byDate[i].name;
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                lbl,
                                style: const TextStyle(fontSize: 9),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (int i = 0; i < byDate.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: byDate[i].sessionsCount.toDouble(),
                              color: accent,
                              width: barWidth,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
      ),
    );
  }

  Widget _rankingCard(
    ThemeProvider theme, {
    required String title,
    required List<SessionGroupRow> groups,
    required String nameLabel,
    required double totalRevenue,
    ValueChanged<SessionGroupRow>? onTap,
  }) {
    return _card(
      title: title,
      child: _table<SessionGroupRow>(
        theme,
        items: groups,
        onTap: onTap,
        columns: [
          _SCol(
            label: nameLabel,
            width: 140,
            alignStart: true,
            cell:
                (g, _) => Text(
                  g.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
          ),
          _SCol(
            label: 'Sessions',
            width: 65,
            cell:
                (g, _) => Text(
                  _n(g.sessionsCount),
                  style: const TextStyle(fontSize: 12),
                ),
          ),
          _SCol(
            label: 'Revenue',
            width: 110,
            cell:
                (g, _) => Text(
                  _money(g.salesRevenue),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
          ),
          _SCol(
            label: 'Share',
            width: 60,
            cell: (g, _) {
              final pct =
                  totalRevenue > 0 ? (g.salesRevenue / totalRevenue) * 100 : 0.0;
              return Text(
                '${pct.toStringAsFixed(1)}%',
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _statusCard(
    ThemeProvider theme,
    List<SessionGroupRow> byStatus,
    double totalRevenue,
  ) {
    return _card(
      title: 'Session Status Overview',
      child: _table<SessionGroupRow>(
        theme,
        items: byStatus,
        columns: [
          _SCol(
            label: 'Status',
            width: 120,
            alignStart: true,
            cell:
                (g, _) => Text(
                  g.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
          ),
          _SCol(
            label: 'Sessions',
            width: 80,
            cell:
                (g, _) => Text(
                  _n(g.sessionsCount),
                  style: const TextStyle(fontSize: 12),
                ),
          ),
          _SCol(
            label: 'Sales',
            width: 75,
            cell:
                (g, _) => Text(
                  _n(g.salesCount),
                  style: const TextStyle(fontSize: 12),
                ),
          ),
          _SCol(
            label: 'Revenue',
            width: 120,
            cell:
                (g, _) => Text(
                  _money(g.salesRevenue),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
          ),
          _SCol(
            label: 'Expenses',
            width: 110,
            cell:
                (g, _) => Text(
                  _money(g.expensesTotal),
                  style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                ),
          ),
          _SCol(
            label: 'Net Cash',
            width: 120,
            cell:
                (g, _) => Text(
                  _money(g.netCashFlow),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color:
                        g.netCashFlow >= 0
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _groupTableCard(
    ThemeProvider theme, {
    required String title,
    required String nameLabel,
    required List<SessionGroupRow> groups,
    required double totalRevenue,
    required SessionGroupSortField sortField,
    required bool ascending,
    required ValueChanged<SessionGroupSortField> onSort,
    ValueChanged<SessionGroupRow>? onTap,
  }) {
    return _card(
      title: title,
      subtitle: onTap != null ? 'Tap a row to filter Sessions Table' : null,
      child: _table<SessionGroupRow>(
        theme,
        items: groups,
        sortField: sortField,
        ascending: ascending,
        onSort: onSort,
        onTap: onTap,
        columns: [
          _SCol(
            label: nameLabel,
            width: 150,
            alignStart: true,
            sort: SessionGroupSortField.name,
            cell:
                (g, _) => Text(
                  g.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
          ),
          _SCol(
            label: 'Sessions',
            width: 80,
            sort: SessionGroupSortField.sessionsCount,
            cell:
                (g, _) => Text(
                  _n(g.sessionsCount),
                  style: const TextStyle(fontSize: 12),
                ),
          ),
          _SCol(
            label: 'Sales',
            width: 75,
            cell:
                (g, _) => Text(
                  _n(g.salesCount),
                  style: const TextStyle(fontSize: 12),
                ),
          ),
          _SCol(
            label: 'Revenue',
            width: 125,
            sort: SessionGroupSortField.salesRevenue,
            cell:
                (g, _) => Text(
                  _money(g.salesRevenue),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
          ),
          _SCol(
            label: 'Share %',
            width: 75,
            cell: (g, _) {
              final pct =
                  totalRevenue > 0 ? (g.salesRevenue / totalRevenue) * 100 : 0.0;
              return Text(
                '${pct.toStringAsFixed(1)}%',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              );
            },
          ),
          _SCol(
            label: 'Expenses',
            width: 115,
            sort: SessionGroupSortField.expensesTotal,
            cell:
                (g, _) => Text(
                  _money(g.expensesTotal),
                  style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                ),
          ),
          _SCol(
            label: 'Net Cash',
            width: 120,
            sort: SessionGroupSortField.netCashFlow,
            cell:
                (g, _) => Text(
                  _money(g.netCashFlow),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color:
                        g.netCashFlow >= 0
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                  ),
                ),
          ),
          _SCol(
            label: 'Records',
            width: 80,
            sort: SessionGroupSortField.totalRecords,
            cell:
                (g, _) => Text(
                  _n(g.totalRecordsCount),
                  style: const TextStyle(fontSize: 12),
                ),
          ),
        ],
      ),
    );
  }

  Widget _table<T>(
    ThemeProvider theme, {
    required List<_SCol<T>> columns,
    required List<T> items,
    void Function(T item)? onTap,
    SessionGroupSortField? sortField,
    bool ascending = false,
    void Function(SessionGroupSortField field)? onSort,
  }) {
    final accent = theme.lightModeColor.prColor300;
    final total = columns.fold<double>(0, (s, c) => s + c.width);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale =
            total < constraints.maxWidth ? constraints.maxWidth / total : 1.0;

        Widget cellBox(_SCol<T> c, Widget child) => SizedBox(
          width: c.width * scale,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Align(
              alignment:
                  c.alignStart ? Alignment.centerLeft : Alignment.centerRight,
              child: child,
            ),
          ),
        );

        Widget header(_SCol<T> c) {
          final active = c.sort != null && c.sort == sortField;
          return InkWell(
            onTap:
                (c.sort != null && onSort != null)
                    ? () => onSort(c.sort!)
                    : null,
            child: cellBox(
              c,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      c.label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: active ? accent : Colors.black87,
                      ),
                    ),
                  ),
                  if (active) ...[
                    const SizedBox(width: 3),
                    Icon(
                      ascending
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      size: 12,
                      color: accent,
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: total * scale,
            child: Column(
              children: [
                Container(
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                  ),
                  child: Row(children: [for (final c in columns) header(c)]),
                ),
                for (int i = 0; i < items.length; i++)
                  InkWell(
                    onTap: onTap != null ? () => onTap(items[i]) : null,
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(
                        color: i.isEven ? Colors.white : Colors.grey.shade50,
                        border: Border(
                          bottom: BorderSide(color: Colors.grey.shade100),
                        ),
                      ),
                      child: Row(
                        children: [
                          for (final c in columns)
                            cellBox(c, c.cell(items[i], i)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Optional standalone route wrapper if navigated directly.
class SessionAnalysisPage extends StatelessWidget {
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;

  const SessionAnalysisPage({
    super.key,
    this.initialStartDate,
    this.initialEndDate,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Session Analysis',
        backAction: () => Navigator.of(context).pop(),
      ),
      body: const Center(
        child: Text('Use Business Session Report to view Session Analysis.'),
      ),
    );
  }
}
