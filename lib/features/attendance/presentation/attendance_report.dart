import 'package:shimmer/shimmer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_report_cubit.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_report_state.dart';
import 'package:flutter_app/features/attendance/models/attendance_analytics_model.dart';
import 'package:flutter_app/features/attendance/presentation/attendance_requests_page.dart';
import 'package:flutter_app/features/attendance/presentation/overtime_onduty_page.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'daily_attendance_detail.dart';

/// Main page for displaying the Attendance Calendar (Daily / Weekly / Monthly)
/// and Check-In/Check-Out report, responsive for compact foldables and wide unfolded screens.
class InOutReportPage extends StatelessWidget {
  const InOutReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BlocProvider(
      create: (context) => AttendanceReportCubit()..fetchReport(),
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Column(
          children: [
            const _ReportHeader(),
            Expanded(
              child: SafeArea(
                top: false,
                left: false,
                right: false,
                child: BlocBuilder<AttendanceReportCubit, AttendanceReportState>(
                builder: (context, state) {
                  if (state.status == ReportStatus.loading) {
                    return _buildLoadingShimmer(context);
                  }

                  final consolidatedByDate = _consolidateByDate(state.records);
                  final isSplit = ResponsiveUtil.isSplitScreen(context);

                  if (isSplit && state.viewMode != AttendanceViewMode.daily) {
                    // Two-pane layout for unfolded foldables (e.g. iPhone Fold / Z Fold) & tablets
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: _buildCalendarOrWeekSection(context, state),
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(0, 20, 20, 20),
                            child: _SelectedDayDetailPanel(
                              state: state,
                              consolidatedByDate: consolidatedByDate,
                              l10n: l10n,
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  // Single-column layout for standard & compact foldable cover screens
                  return RefreshIndicator(
                    onRefresh: () => context.read<AttendanceReportCubit>().fetchReport(),
                    child: ListView(
                      padding: EdgeInsets.all(ResponsiveUtil.horizontalPadding(context)),
                      children: [
                        if (state.viewMode != AttendanceViewMode.daily) ...[
                          _buildCalendarOrWeekSection(context, state),
                          const SizedBox(height: 16),
                        ],
                        _SelectedDayDetailPanel(
                          state: state,
                          consolidatedByDate: consolidatedByDate,
                          l10n: l10n,
                        ),
                      ],
                    ),
                  );
                },
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarOrWeekSection(BuildContext context, AttendanceReportState state) {
    if (state.viewMode == AttendanceViewMode.monthly) {
      return Column(
        children: [
          _MonthlyCalendarCard(state: state),
          const SizedBox(height: 12),
          const _StatusLegend(),
        ],
      );
    }
    return Column(
      children: [
        _WeeklyCalendarStrip(state: state),
        const SizedBox(height: 12),
        const _StatusLegend(),
      ],
    );
  }

  Widget _buildLoadingShimmer(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Shimmer.fromColors(
      baseColor: isDark ? Colors.grey[800]! : Colors.grey[300]!,
      highlightColor: isDark ? Colors.grey[700]! : Colors.grey[100]!,
      child: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: 3,
        itemBuilder: (context, index) => Container(
          height: index == 0 ? 240 : 120,
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }

  /// Consolidates raw `hr.attendance` punches by local date (`yyyy-MM-dd`).
  Map<String, Map<String, dynamic>> _consolidateByDate(List<dynamic> records) {
    final Map<String, List<Map<String, dynamic>>> groups = {};
    for (final rawRec in records) {
      if (rawRec is! Map) continue;
      final rec = Map<String, dynamic>.from(rawRec);
      final rawCheckIn = rec['check_in'];
      if (rawCheckIn == null || rawCheckIn == false) continue;

      final checkInLocal =
          DateTime.parse("${rawCheckIn.toString().replaceAll(' ', 'T')}Z").toLocal();
      final dateKey = DateFormat('yyyy-MM-dd').format(checkInLocal);
      groups.putIfAbsent(dateKey, () => []).add(rec);
    }

    final Map<String, Map<String, dynamic>> result = {};
    for (final entry in groups.entries) {
      final dayRecords = entry.value;
      dayRecords.sort((a, b) => a['check_in'].toString().compareTo(b['check_in'].toString()));
      final earliest = dayRecords.first;

      double totalWorked = 0.0;
      double totalOT = 0.0;
      double totalValidatedOT = 0.0;
      String? latestOutStr;
      DateTime? latestOut;
      Map<String, dynamic>? latestOutRec;
      bool stillWorking = false;
      bool hasAutoCheckOut = false;

      for (final rec in dayRecords) {
        if (rec['out_mode']?.toString() == 'auto_check_out') {
          hasAutoCheckOut = true;
        }
        double wHours = (rec['worked_hours'] ?? 0.0).toDouble();
        final inVal = rec['check_in'];
        final outVal = rec['check_out'];
        if (inVal != null) {
          try {
            final inTime = DateTime.parse("${inVal.toString().replaceAll(' ', 'T')}Z").toLocal();
            if (outVal != null && outVal != false && outVal.toString().isNotEmpty) {
              final outTime = DateTime.parse("${outVal.toString().replaceAll(' ', 'T')}Z").toLocal();
              if (wHours <= 0.0) {
                final diffSec = outTime.difference(inTime).inSeconds;
                if (diffSec > 0) wHours = diffSec / 3600.0;
              }
              if (latestOut == null || outTime.isAfter(latestOut)) {
                latestOut = outTime;
                latestOutStr = outVal.toString();
                latestOutRec = rec;
              }
            } else {
              stillWorking = true;
              if (wHours <= 0.0) {
                final diffSec = DateTime.now().difference(inTime).inSeconds;
                if (diffSec > 0) wHours = diffSec / 3600.0;
              }
            }
          } catch (_) {}
        }
        totalWorked += wHours;
        totalOT += (rec['overtime_hours'] ?? 0.0).toDouble();
        totalValidatedOT += (rec['validated_overtime_hours'] ?? 0.0).toDouble();
      }

      result[entry.key] = {
        'check_in': earliest['check_in'],
        'check_out': stillWorking ? false : latestOutStr,
        'worked_hours': totalWorked,
        'overtime_hours': totalOT,
        'validated_overtime_hours': totalValidatedOT,
        'has_auto_checkout': hasAutoCheckOut,
        'in_latitude': earliest['in_latitude'],
        'in_longitude': earliest['in_longitude'],
        'out_latitude': latestOutRec?['out_latitude'],
        'out_longitude': latestOutRec?['out_longitude'],
        'entries': dayRecords,
      };
    }
    return result;
  }
}

// =============================================================================
// HEADER WITH DAILY / WEEKLY / MONTHLY SWITCHER
// =============================================================================

class _ReportHeader extends StatelessWidget {
  const _ReportHeader();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isCompact = ResponsiveUtil.isCompact(context);
    return BlocBuilder<AttendanceReportCubit, AttendanceReportState>(
      builder: (context, state) {
        final cubit = context.read<AttendanceReportCubit>();
        return Container(
          padding: EdgeInsets.fromLTRB(
            ResponsiveUtil.horizontalPadding(context),
            MediaQuery.of(context).padding.top + 8,
            ResponsiveUtil.horizontalPadding(context),
            18,
          ),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1E1B4B), AppColors.indigo, AppColors.brightBlue],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(28),
              bottomRight: Radius.circular(28),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios, color: AppColors.cardBg, size: 20),
                  ),
                  Expanded(
                    child: Text(
                      l10n.attendance_report,
                      style: TextStyle(
                        color: AppColors.cardBg,
                        fontSize: isCompact ? 17 : 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Grace & Regularisation',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AttendanceRequestsPage(initialDate: state.selectedDate),
                      ),
                    ),
                    icon: const Icon(Icons.edit_note_rounded, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Daily / Weekly / Monthly Segmented Toggle
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    _ViewModeButton(
                      label: 'Daily',
                      selected: state.viewMode == AttendanceViewMode.daily,
                      onTap: () => cubit.setViewMode(AttendanceViewMode.daily),
                    ),
                    _ViewModeButton(
                      label: 'Weekly',
                      selected: state.viewMode == AttendanceViewMode.weekly,
                      onTap: () => cubit.setViewMode(AttendanceViewMode.weekly),
                    ),
                    _ViewModeButton(
                      label: 'Monthly',
                      selected: state.viewMode == AttendanceViewMode.monthly,
                      onTap: () => cubit.setViewMode(AttendanceViewMode.monthly),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ViewModeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ViewModeButton({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.indigo : Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// MONTHLY CALENDAR GRID
// =============================================================================

class _MonthlyCalendarCard extends StatelessWidget {
  final AttendanceReportState state;
  const _MonthlyCalendarCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AttendanceReportCubit>();
    final month = state.focusedMonth;
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final firstWeekday = DateTime(month.year, month.month, 1).weekday; // 1=Mon..7=Sun
    final leadingEmpty = firstWeekday - 1;
    final totalCells = leadingEmpty + daysInMonth;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => cubit.changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(
                DateFormat('MMMM yyyy').format(month),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              IconButton(
                onPressed: () => cubit.changeMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _WeekdayLabel('M'),
              _WeekdayLabel('T'),
              _WeekdayLabel('W'),
              _WeekdayLabel('T'),
              _WeekdayLabel('F'),
              _WeekdayLabel('S'),
              _WeekdayLabel('S'),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.0,
            ),
            itemCount: totalCells,
            itemBuilder: (context, index) {
              if (index < leadingEmpty) return const SizedBox.shrink();
              final dayNum = index - leadingEmpty + 1;
              final date = DateTime(month.year, month.month, dayNum);
              final key = DateFormat('yyyy-MM-dd').format(date);
              final analytics = state.analyticsByDate[key];
              final isSelected = DateUtils.isSameDay(date, state.selectedDate);
              final dotColor = analytics?.statusColor;

              return GestureDetector(
                onTap: () => cubit.selectDate(date),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.indigo
                        : (dotColor != null
                            ? dotColor.withValues(alpha: 0.12)
                            : Colors.transparent),
                    borderRadius: BorderRadius.circular(10),
                    border: DateUtils.isSameDay(date, DateTime.now()) && !isSelected
                        ? Border.all(color: AppColors.indigo, width: 1.5)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      if (dotColor != null) ...[
                        const SizedBox(height: 3),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.white : dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  final String text;
  const _WeekdayLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

// =============================================================================
// WEEKLY CALENDAR STRIP
// =============================================================================

class _WeeklyCalendarStrip extends StatelessWidget {
  final AttendanceReportState state;
  const _WeeklyCalendarStrip({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AttendanceReportCubit>();
    final start = state.fromDate;
    final days = List.generate(7, (i) => start.add(Duration(days: i)));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${DateFormat('dd MMM').format(days.first)} - ${DateFormat('dd MMM yyyy').format(days.last)}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: days.map((date) {
              final key = DateFormat('yyyy-MM-dd').format(date);
              final analytics = state.analyticsByDate[key];
              final isSelected = DateUtils.isSameDay(date, state.selectedDate);
              final color = analytics?.statusColor ?? Colors.grey;

              return Expanded(
                child: GestureDetector(
                  onTap: () => cubit.selectDate(date),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.indigo : color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          DateFormat('E').format(date).substring(0, 2),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.white70
                                : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? Colors.white
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.white : color,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// LEGEND
// =============================================================================

class _StatusLegend extends StatelessWidget {
  const _StatusLegend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: const [
        _LegendDot(label: 'Present', color: AppColors.successGreen),
        _LegendDot(label: 'Absent', color: AppColors.dangerRed),
        _LegendDot(label: 'Leave', color: AppColors.brightBlue),
        _LegendDot(label: 'Late In', color: AppColors.orange),
        _LegendDot(label: 'Early Out', color: Colors.deepPurple),
        _LegendDot(label: 'Week Off', color: Colors.blueGrey),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// SELECTED DAY DETAIL + QUICK ACTIONS PANEL
// =============================================================================

class _SelectedDayDetailPanel extends StatelessWidget {
  final AttendanceReportState state;
  final Map<String, Map<String, dynamic>> consolidatedByDate;
  final AppLocalizations l10n;

  const _SelectedDayDetailPanel({
    required this.state,
    required this.consolidatedByDate,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final key = DateFormat('yyyy-MM-dd').format(state.selectedDate);
    final AttendanceAnalyticsDay? analytics = state.analyticsByDate[key];
    final Map<String, dynamic>? record = consolidatedByDate[key];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Selected Date & Status Summary Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).shadowColor.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DateFormat('d EEE, MMM yyyy').format(state.selectedDate),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (analytics != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: analytics.statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: analytics.statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            analytics.statusLabel,
                            style: TextStyle(
                              color: analytics.statusColor,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (analytics?.shiftName != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Shift: ${analytics!.shiftName}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
              if (analytics != null) ...[
                const SizedBox(height: 14),
                Builder(
                  builder: (context) {
                    // Use attendance.grace.analytics values so Mobile matches HRMS Web 1:1
                    final worked = analytics.workedHours;
                    final breakHours = analytics.outTime;
                    final expected = (analytics.expectedCheckOut > analytics.expectedCheckIn)
                        ? (analytics.expectedCheckOut - analytics.expectedCheckIn) / 60.0
                        : analytics.hoursPerDay;
                    final balance = worked - expected;
                    final ot = analytics.overtimeHours;
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: _MetricTile(label: 'WORKED', value: _fmtHm(worked), accent: AppColors.indigo)),
                            const SizedBox(width: 8),
                            Expanded(child: _MetricTile(label: 'EXTRA HRS', value: _fmtHm(ot), accent: AppColors.successGreen)),
                            const SizedBox(width: 8),
                            Expanded(child: _MetricTile(label: 'BREAK', value: _fmtHm(breakHours), accent: AppColors.orange)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _MetricTile(
                                label: 'EXPECTED',
                                value: '${expected.toStringAsFixed(expected == expected.roundToDouble() ? 0 : 1)}h',
                                accent: AppColors.brightBlue,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _MetricTile(
                                label: 'BALANCE',
                                value: '${balance < 0 ? '-' : '+'}${_fmtHm(balance.abs())}',
                                accent: balance < 0 ? AppColors.dangerRed : AppColors.successGreen,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _MetricTile(
                                label: 'DATE',
                                value: DateFormat('dd MMM').format(state.selectedDate),
                                accent: Colors.blueGrey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
              if (analytics != null && (analytics.isHalfDayLeave || analytics.status == 'on_leave' || analytics.holidayName != null)) ...[
                const SizedBox(height: 12),
                Text(
                  'EVENTS & ACTIVITIES',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (analytics.isHalfDayLeave || analytics.status == 'on_leave')
                      _InfoChip(
                        analytics.isHalfDayLeave ? 'Half Day Leave' : 'On Leave',
                        Colors.orange.shade800,
                      ),
                    if (analytics.holidayName != null)
                      _InfoChip(analytics.holidayName!, Colors.blueGrey),
                  ],
                ),
              ],
              if (analytics != null && (analytics.isLate || analytics.isEarlyOut || analytics.lateApproved)) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (analytics.isLate)
                      _InfoChip('Late: ${analytics.lateTime ?? '${analytics.lateMinutes.round()}m'}', AppColors.orange),
                    if (analytics.isEarlyOut)
                      _InfoChip('Early Out: ${analytics.earlyOutTime ?? '${analytics.earlyOutMinutes.round()}m'}', Colors.deepPurple),
                    if (analytics.lateApproved)
                      const _InfoChip('Grace Approved', AppColors.successGreen),
                  ],
                ),
              ],
              if (record?['has_auto_checkout'] == true) ...[
                const SizedBox(height: 8),
                _InfoChip('Auto Check-Out Recorded (+4h after shift)', Colors.amber.shade800),
              ],
              const SizedBox(height: 14),
              // Uniform 3-Column Quick Action Bar
              Row(
                children: [
                  Expanded(
                    child: _QuickActionChipButton(
                      icon: Icons.timer_rounded,
                      label: 'Grace',
                      color: AppColors.orange,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AttendanceRequestsPage(
                            initialDate: state.selectedDate,
                            initialTab: 0,
                            initialGraceType: analytics?.isEarlyOut == true && analytics?.isLate != true
                                ? 'early_checkout'
                                : 'late_checkin',
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickActionChipButton(
                      icon: Icons.edit_calendar_rounded,
                      label: 'Regularise',
                      color: AppColors.indigo,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AttendanceRequestsPage(
                            initialDate: state.selectedDate,
                            initialTab: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickActionChipButton(
                      icon: Icons.more_time_rounded,
                      label: 'OT / OD',
                      color: AppColors.brightBlue,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OvertimeOnDutyPage(
                            initialDate: state.selectedDate,
                            initialTab: 0,
                            eligibleHours: analytics?.eligibleExtraHours,
                            workedHours: analytics?.workedHours,
                            scheduledHours: analytics?.hoursPerDay,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (record != null)
          _AttendanceCard(record: record)
        else
          Container(
            padding: const EdgeInsets.all(20),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              analytics?.holidayName ?? l10n.no_records_found,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String text;
  final Color color;
  const _InfoChip(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

String _fmtHm(double hours) {
  final totalMin = (hours.abs() * 60).round();
  final h = totalMin ~/ 60;
  final m = totalMin % 60;
  if (h > 0 && m > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
  if (h > 0) return '${h}h';
  return '${m}m';
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;
  const _MetricTile({required this.label, required this.value, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionChipButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// ATTENDANCE RECORD CARD (WITH AUTO CHECK-OUT INDICATOR)
// =============================================================================

class _AttendanceCard extends StatelessWidget {
  final dynamic record;
  const _AttendanceCard({required this.record});

  String _formatDuration(double hours, AppLocalizations l10n) {
    if (hours <= 0) return l10n.duration_mins(0);
    final int totalMinutes = (hours * 60).round();
    final int h = totalMinutes ~/ 60;
    final int m = totalMinutes % 60;
    if (h > 0) {
      if (m > 0) return l10n.duration_hours_mins(h, m);
      return h == 1 ? l10n.duration_hours_one : l10n.duration_hours(h);
    }
    return m == 1 ? l10n.duration_mins_one : l10n.duration_mins(m);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rawCheckIn = record['check_in'];
    final rawCheckOut = record['check_out'];
    final overtimeHours = (record['overtime_hours'] ?? 0.0).toDouble();
    final validatedOT = (record['validated_overtime_hours'] ?? 0.0).toDouble();
    final hasAutoCheckOut = record['has_auto_checkout'] == true;

    if (rawCheckIn == null || rawCheckIn == false) return const SizedBox.shrink();

    final DateTime checkIn = DateTime.parse("${rawCheckIn.toString().replaceAll(' ', 'T')}Z").toLocal();
    DateTime? checkOut;
    if (rawCheckOut != null && rawCheckOut is String && rawCheckOut.isNotEmpty) {
      checkOut = DateTime.parse("${rawCheckOut.toString().replaceAll(' ', 'T')}Z").toLocal();
    }
    final bool isClosed = checkOut != null;
    final double displayWorkedHours = (record['worked_hours'] ?? 0.0).toDouble();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border(
          left: BorderSide(
            color: isClosed ? AppColors.successGreen : AppColors.orange,
            width: 4,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => DailyAttendanceDetailPage(record: record),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        DateFormat('EEEE, dd MMM').format(checkIn),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    Text(
                      _formatDuration(displayWorkedHours, l10n),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.indigo,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${l10n.check_in}: ${DateFormat('hh:mm a').format(checkIn)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      isClosed
                          ? '${l10n.check_out}: ${DateFormat('hh:mm a').format(checkOut)}'
                          : 'Working',
                      style: TextStyle(
                        fontSize: 12,
                        color: isClosed ? null : AppColors.orange,
                        fontWeight: isClosed ? FontWeight.normal : FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (hasAutoCheckOut || overtimeHours > 0 || validatedOT > 0) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (hasAutoCheckOut)
                        _InfoChip('Auto Check-Out', Colors.amber.shade800),
                      if (overtimeHours > 0)
                        _InfoChip('+${_formatDuration(overtimeHours, l10n)} OT', AppColors.successGreen),
                      if (validatedOT > 0)
                        _InfoChip('${l10n.validated_overtime}: ${validatedOT.toStringAsFixed(2)}h', AppColors.brightBlue),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
