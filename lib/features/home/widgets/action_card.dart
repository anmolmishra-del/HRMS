import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_app/routes.dart';

/// Modern Bento-style Quick Action Tile with full-text visibility (no truncation).
class AttendanceActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? routeName;

  const AttendanceActionCard({
    super.key,
    required this.title,
    this.subtitle = '',
    required this.icon,
    required this.color,
    this.routeName,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompact = ResponsiveUtil.isCompact(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (routeName != null) {
            Navigator.pushNamed(context, routeName!);
          }
        },
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 10 : 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withValues(alpha: isDark ? 0.28 : 0.16),
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(isCompact ? 7 : 9),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: 0.2),
                      color.withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: isCompact ? 18 : 20, color: color),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: isCompact ? 12 : 13,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AttendanceActions extends StatelessWidget {
  final int itemCount;
  const AttendanceActions({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isCompact = ResponsiveUtil.isCompact(context);

    final List<Map<String, dynamic>> actions = [
      {
        'title': l10n.leaves,
        'subtitle': l10n.home_action_apply_track,
        'icon': Icons.calendar_month_rounded,
        'color': AppColors.primaryPurple,
        'routeName': Routes.leaveList,
      },
      {
        'title': l10n.home_action_attendance,
        'subtitle': l10n.home_action_daily_monthly,
        'icon': Icons.fact_check_rounded,
        'color': AppColors.successGreen,
        'routeName': Routes.inOutReport,
      },
      {
        'title': l10n.home_action_grace_reg,
        'subtitle': l10n.home_action_late_early,
        'icon': Icons.edit_calendar_rounded,
        'color': const Color(0xFF6C63FF),
        'routeName': Routes.attendanceRequests,
      },
      {
        'title': l10n.home_action_ot_onduty,
        'subtitle': l10n.home_action_extra_hours,
        'icon': Icons.more_time_rounded,
        'color': const Color(0xFF3F51B5),
        'routeName': Routes.overtimeOnDuty,
      },
      {
        'title': l10n.home_action_holidays,
        'subtitle': l10n.company_calendar,
        'icon': Icons.celebration_rounded,
        'color': const Color(0xFF00ACC1),
        'routeName': Routes.holidayCalendar,
      },
      {
        'title': l10n.ai_chat_bot,
        'subtitle': l10n.home_action_hr_assistant,
        'icon': Icons.smart_toy_rounded,
        'color': const Color(0xFFFF6D00),
        'routeName': Routes.aichatbot,
      },
    ];

    final visibleActions = actions.take(itemCount).toList();

    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: visibleActions.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: ResponsiveUtil.getCrossAxisCount(context, compact: 2, mobile: 2, tablet: 3),
        crossAxisSpacing: isCompact ? 8 : 12,
        mainAxisSpacing: isCompact ? 8 : 12,
        childAspectRatio: isCompact ? 2.0 : (ResponsiveUtil.isTablet(context) ? 2.4 : 2.15),
      ),
      itemBuilder: (context, index) {
        final action = visibleActions[index];
        return AttendanceActionCard(
          title: action['title'],
          subtitle: action['subtitle'],
          icon: action['icon'],
          color: action['color'],
          routeName: action['routeName'],
        );
      },
    );
  }
}
