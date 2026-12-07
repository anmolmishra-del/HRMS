import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_cubit.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_state.dart';
import 'package:flutter_app/features/leave/cubit/leave_cubit.dart';
import 'package:flutter_app/features/leave/cubit/leave_state.dart';
import 'package:flutter_app/features/notifications/cubit/notification_cubit.dart';
import 'package:flutter_app/routes.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Executive KPI summary strip for the Home Dashboard.
/// Displays live Today Hours, Shift Status, Leave Balance, and Unread Alerts.
class DashboardKpiStrip extends StatelessWidget {
  const DashboardKpiStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final isCompact = ResponsiveUtil.isCompact(context);
    final isTablet = ResponsiveUtil.isTablet(context);

    return BlocBuilder<AttendanceCubit, AttendanceState>(
      builder: (context, attState) {
        return BlocBuilder<LeaveCubit, LeaveState>(
          builder: (context, leaveState) {
            return BlocBuilder<NotificationCubit, NotificationState>(
              builder: (context, notifState) {
                final totalRemainingLeaves = leaveState.leaveTypes.fold<double>(
                  0.0,
                  (sum, t) => sum + (t.remainingLeaves > 0 ? t.remainingLeaves : 0),
                );
                final unreadCount = notifState.unreadCount;

                final items = [
                  _KpiItem(
                    label: 'Today',
                    value: attState.todayHours.isEmpty ? '00:00' : attState.todayHours,
                    sub: attState.isCheckedIn ? 'Active' : 'Checked Out',
                    icon: Icons.timer_rounded,
                    color: attState.isCheckedIn ? AppColors.orange : AppColors.successGreen,
                    onTap: () => Navigator.pushNamed(context, Routes.inOutReport),
                  ),
                  _KpiItem(
                    label: 'Leave Bal.',
                    value: totalRemainingLeaves.toStringAsFixed(
                      totalRemainingLeaves == totalRemainingLeaves.roundToDouble() ? 0 : 1,
                    ),
                    sub: 'Days Available',
                    icon: Icons.beach_access_rounded,
                    color: AppColors.brightBlue,
                    onTap: () => Navigator.pushNamed(context, Routes.leaveList),
                  ),
                  _KpiItem(
                    label: 'Shift',
                    value: attState.shiftInfo?.displayShiftName ?? 'Standard',
                    sub: attState.shiftInfo?.displayTodayTiming ?? '09:00 - 18:00',
                    icon: Icons.schedule_rounded,
                    color: AppColors.indigo,
                    onTap: () => Navigator.pushNamed(context, Routes.jobdetails),
                  ),
                  _KpiItem(
                    label: 'Alerts',
                    value: '$unreadCount',
                    sub: unreadCount == 1 ? 'Unread' : 'Notifications',
                    icon: Icons.notifications_active_rounded,
                    color: const Color(0xFF8E24AA),
                    onTap: () => Navigator.pushNamed(context, Routes.notifications),
                  ),
                ];

                final crossAxisCount = isTablet && !ResponsiveUtil.isSplitScreen(context) ? 4 : 2;

                return GridView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: isCompact ? 8 : 12,
                    mainAxisSpacing: isCompact ? 8 : 12,
                    childAspectRatio: isCompact ? 1.55 : (isTablet ? 1.8 : 1.75),
                  ),
                  itemBuilder: (context, index) => _KpiCard(item: items[index]),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _KpiItem {
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _KpiItem({
    required this.label,
    required this.value,
    required this.sub,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class _KpiCard extends StatelessWidget {
  final _KpiItem item;
  const _KpiCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: item.color.withValues(alpha: isDark ? 0.28 : 0.16),
            ),
            boxShadow: [
              BoxShadow(
                color: item.color.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: item.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(item.icon, size: 15, color: item.color),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    item.sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: item.color,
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
