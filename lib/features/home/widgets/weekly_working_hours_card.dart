import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_cubit.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_state.dart';
import 'package:flutter_app/l10n/app_localizations.dart';

/// Modern Weekly Working Hours analytics card with gradient bars and today highlight.
class WeeklyWorkingHoursCard extends StatelessWidget {
  const WeeklyWorkingHoursCard({super.key});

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

  String _formatCompactDuration(double hours) {
    if (hours <= 0) return '';
    final int totalMinutes = (hours * 60).round();
    final int h = totalMinutes ~/ 60;
    final int m = totalMinutes % 60;
    if (h > 0) return m > 0 ? '${h}h' : '${h}h';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    const List<String> dayNames = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final todayIndex = DateTime.now().weekday - 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<AttendanceCubit, AttendanceState>(
      builder: (context, state) {
        final l10n = AppLocalizations.of(context)!;
        final List<double> hoursList = state.weeklyHours;
        final double totalHours = hoursList.fold(0.0, (sum, val) => sum + val);
        final activeDays = hoursList.where((h) => h > 0).length;
        final double avgHours = activeDays > 0 ? totalHours / activeDays : 0.0;

        final double maxHours = hoursList.fold(0.0, (max, val) => val > max ? val : max);
        final double scaleLimit = maxHours > 9.0 ? maxHours : 9.0;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.indigo.withValues(alpha: 0.08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.this_week,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatDuration(totalHours, l10n),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.brightBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        l10n.home_avg_per_day(avgHours.toStringAsFixed(1)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brightBlue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Bar Chart (flexible height so larger iOS/Android font scales never overflow)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (index) {
                    final double hours = hoursList[index];
                    final bool isToday = index == todayIndex;
                    final double pct = scaleLimit > 0 ? (hours / scaleLimit).clamp(0.0, 1.0) : 0.0;
                    final double barHeight = 8 + (pct * 58);

                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            hours > 0 ? _formatCompactDuration(hours) : '',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: isToday ? AppColors.indigo : AppColors.brightBlue,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 14,
                            height: barHeight,
                            decoration: BoxDecoration(
                              gradient: hours > 0
                                  ? LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: isToday
                                          ? [AppColors.indigo, AppColors.brightBlue]
                                          : [
                                              AppColors.brightBlue.withValues(alpha: 0.65),
                                              const Color(0xFF38BDF8),
                                            ],
                                    )
                                  : null,
                              color: hours > 0 ? null : Colors.grey.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isToday ? AppColors.indigo : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              dayNames[index],
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: isToday
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ),
            ],
          ),
        );
      },
    );
  }
}
