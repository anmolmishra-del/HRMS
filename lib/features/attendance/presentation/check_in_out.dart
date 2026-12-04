import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_cubit.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_state.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

/// Executive Hero Check-In / Check-Out Card with live status indicator,
/// employee shift badge, progress ring, and gradient action button.
class CheckInOutCard extends StatelessWidget {
  const CheckInOutCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final screenHeight = MediaQuery.of(context).size.height;
    final isShortScreen = screenHeight < 780;
    final isCompact = ResponsiveUtil.isCompact(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ringSize = isCompact ? 76.0 : (isShortScreen ? 84.0 : 104.0);

    return BlocListener<AttendanceCubit, AttendanceState>(
      listener: (context, state) {
        if (state.status == AttendanceStatus.failure && state.errorMessage != null) {
          String errorText = state.errorMessage!;
          if (errorText == "Session expired") errorText = l10n.session_expired;
          if (errorText == "Session info missing") errorText = l10n.session_info_missing;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorText),
              backgroundColor: AppColors.dangerRed,
              behavior: SnackBarBehavior.fixed,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
          context.read<AttendanceCubit>().clearMessages();
        } else if (state.successMessage != null) {
          String successText = state.successMessage!;
          if (successText == "Checked in successfully") successText = l10n.checked_in_success;
          if (successText == "Checked out successfully") successText = l10n.checked_out_success;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(successText),
              backgroundColor: AppColors.successGreen,
              behavior: SnackBarBehavior.fixed,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
          context.read<AttendanceCubit>().clearMessages();
        }
      },
      child: BlocBuilder<AttendanceCubit, AttendanceState>(
        builder: (context, state) {
          final isCheckedIn = state.isCheckedIn;
          final todayHoursStr = state.todayHours;
          final isLoading = state.status == AttendanceStatus.loading;

          double workedHours = 0.0;
          if (todayHoursStr.contains(':')) {
            final parts = todayHoursStr.split(':');
            if (parts.length == 2) {
              workedHours = (double.tryParse(parts[0]) ?? 0.0) +
                  ((double.tryParse(parts[1]) ?? 0.0) / 60.0);
            }
          } else {
            workedHours = double.tryParse(todayHoursStr) ?? 0.0;
          }
          final targetHours = state.shiftInfo?.calendar?.hoursPerDay ?? 8.0;
          final double progress = (workedHours / (targetHours > 0 ? targetHours : 8.0)).clamp(0.0, 1.0);
          final statusColor = isCheckedIn ? AppColors.orange : AppColors.successGreen;

          return Container(
            padding: EdgeInsets.all(isCompact ? 14 : 18),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppColors.indigo.withValues(alpha: 0.1),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.indigo.withValues(alpha: isDark ? 0.18 : 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Live Status Pill + Date
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isCheckedIn ? 'ON DUTY' : 'READY TO PUNCH',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      DateFormat('EEE, d MMM yyyy').format(DateTime.now()),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: isShortScreen ? 12 : 16),

                // Center Row: Progress Ring + Live Clock & Target Bar
                Row(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: ringSize,
                          height: ringSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: statusColor.withValues(alpha: 0.06),
                          ),
                        ),
                        SizedBox(
                          height: ringSize,
                          width: ringSize,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: isCompact ? 6 : 8,
                            strokeCap: StrokeCap.round,
                            backgroundColor: AppColors.progressBg.withValues(alpha: 0.35),
                            valueColor: AlwaysStoppedAnimation(statusColor),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              todayHoursStr,
                              style: TextStyle(
                                fontSize: isCompact ? 15 : 19,
                                fontWeight: FontWeight.w900,
                                color: statusColor,
                              ),
                            ),
                            Text(
                              l10n.working_hours,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(width: isCompact ? 12 : 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            DateFormat.jm().format(DateTime.now()),
                            style: TextStyle(
                              fontSize: isCompact ? 20 : 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (state.shiftInfo != null)
                            Builder(
                              builder: (context) {
                                final rawName = state.shiftInfo!.displayShiftName;
                                final cleanName = rawName.replaceAll(RegExp(r'\s*\[[^\]]*\]'), '').trim();
                                final label = cleanName.isNotEmpty ? cleanName : rawName;
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.indigo.withValues(alpha: 0.09),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '$label • ${state.shiftInfo!.displayTodayTiming}',
                                      maxLines: 1,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.indigo,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              backgroundColor: AppColors.progressBg.withValues(alpha: 0.3),
                              valueColor: AlwaysStoppedAnimation(statusColor),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(progress * 100).round()}% of ${targetHours.toStringAsFixed(0)}h daily target',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                SizedBox(height: isShortScreen ? 12 : 16),

                // Gradient Action Button
                Container(
                  width: double.infinity,
                  height: isShortScreen ? 44 : 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      colors: isCheckedIn
                          ? [const Color(0xFFEF4444), const Color(0xFFDC2626)]
                          : [const Color(0xFF10B981), const Color(0xFF059669)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (isCheckedIn ? AppColors.dangerRed : AppColors.successGreen)
                            .withValues(alpha: 0.3),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: isLoading ? null : () => context.read<AttendanceCubit>().toggleAttendance(),
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(isCheckedIn ? Icons.logout_rounded : Icons.login_rounded, size: 20),
                              const SizedBox(width: 10),
                              Text(
                                isCheckedIn ? l10n.check_out : l10n.check_in,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
