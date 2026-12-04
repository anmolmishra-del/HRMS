import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';

/// Represents a single day's record from `attendance.grace.analytics` SQL view.
/// Keyed by `date` (yyyy-MM-dd) since SQL `id` is generated via `row_number()`.
class AttendanceAnalyticsDay {
  final String date; // yyyy-MM-dd
  final String? minCheckIn;
  final String? maxCheckOut;
  final double workedHours;
  final double outTime;
  final double expectedCheckIn; // minutes from midnight
  final double expectedCheckOut; // minutes from midnight
  final double lateMinutes;
  final double earlyOutMinutes;
  final bool isLate;
  final bool isEarlyOut;
  final String? lateTime;
  final String? earlyOutTime;
  final bool isHoliday;
  final String? holidayName;
  final bool isWeekOff;
  final String status; // present, absent, invalid_attendance, half_day, late_in, early_out, on_duty, on_leave, work_from_home, holiday, week_off
  final bool lateApproved;
  final double hoursPerDay;
  final double allowedOtLimit;
  final bool otEligible;
  final double overtimeHours;
  final String? shiftName;
  final String? workMode;
  final bool isHalfDayLeave;
  final bool canRequestLate;
  final bool canRequestOt;
  final int applicableLateGrace;
  final int applicableEarlyGrace;
  final double applicableMinOtHours;

  const AttendanceAnalyticsDay({
    required this.date,
    this.minCheckIn,
    this.maxCheckOut,
    this.workedHours = 0.0,
    this.outTime = 0.0,
    this.expectedCheckIn = 0.0,
    this.expectedCheckOut = 0.0,
    this.lateMinutes = 0.0,
    this.earlyOutMinutes = 0.0,
    this.isLate = false,
    this.isEarlyOut = false,
    this.lateTime,
    this.earlyOutTime,
    this.isHoliday = false,
    this.holidayName,
    this.isWeekOff = false,
    this.status = 'absent',
    this.lateApproved = false,
    this.hoursPerDay = 8.0,
    this.allowedOtLimit = 10.0,
    this.otEligible = false,
    this.overtimeHours = 0.0,
    this.shiftName,
    this.workMode,
    this.isHalfDayLeave = false,
    this.canRequestLate = false,
    this.canRequestOt = false,
    this.applicableLateGrace = 15,
    this.applicableEarlyGrace = 0,
    this.applicableMinOtHours = 2.0,
  });

  factory AttendanceAnalyticsDay.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsDay(
      date: json['date']?.toString() ?? '',
      minCheckIn: _cleanStr(json['min_check_in']),
      maxCheckOut: _cleanStr(json['max_check_out']),
      workedHours: _toDouble(json['worked_hours']),
      outTime: _toDouble(json['out_time']),
      expectedCheckIn: _toDouble(json['expected_check_in']),
      expectedCheckOut: _toDouble(json['expected_check_out']),
      lateMinutes: _toDouble(json['late_minutes']),
      earlyOutMinutes: _toDouble(json['early_out_minutes']),
      isLate: json['is_late'] == true,
      isEarlyOut: json['is_early_out'] == true,
      lateTime: _cleanStr(json['late_time']),
      earlyOutTime: _cleanStr(json['early_out_time']),
      isHoliday: json['is_holiday'] == true,
      holidayName: _cleanStr(json['holiday_name']),
      isWeekOff: json['is_week_off'] == true,
      status: json['status']?.toString() ?? 'absent',
      lateApproved: json['late_approved'] == true,
      hoursPerDay: _toDouble(json['hours_per_day'], fallback: 8.0),
      allowedOtLimit: _toDouble(json['allowed_ot_limit'], fallback: 10.0),
      otEligible: json['ot_eligible'] == true,
      overtimeHours: _toDouble(json['overtime_hours']),
      shiftName: _cleanStr(json['shift_name']),
      workMode: _cleanStr(json['work_mode']),
      isHalfDayLeave: json['is_half_day_leave'] == true,
      canRequestLate: json['can_request_late'] == true,
      canRequestOt: json['can_request_ot'] == true,
      applicableLateGrace: _toInt(json['applicable_late_grace_period'], fallback: 15),
      applicableEarlyGrace: _toInt(json['applicable_early_logout_grace_period']),
      applicableMinOtHours: _toDouble(json['applicable_minimum_ot_hours'], fallback: 2.0),
    );
  }

  /// Human-readable status label for calendar badges and legends.
  String get statusLabel {
    if (status == 'on_leave' && isHalfDayLeave) {
      return 'Half-Day Leave';
    }
    switch (status) {
      case 'present':
        return 'Present';
      case 'absent':
        return 'Absent';
      case 'on_leave':
        return 'Leave';
      case 'late_in':
        return 'Late In';
      case 'early_out':
        return 'Early Out';
      case 'week_off':
        return 'Week Off';
      case 'holiday':
        return 'Holiday';
      case 'half_day':
        return 'Half Day';
      case 'on_duty':
        return 'On Duty';
      case 'work_from_home':
        return 'WFH';
      case 'invalid_attendance':
        return 'Invalid';
      default:
        return status;
    }
  }

  /// Color associated with each attendance status.
  Color get statusColor {
    switch (status) {
      case 'present':
        return AppColors.successGreen;
      case 'absent':
      case 'invalid_attendance':
        return AppColors.dangerRed;
      case 'on_leave':
      case 'half_day':
        return AppColors.brightBlue;
      case 'late_in':
        return AppColors.orange;
      case 'early_out':
        return Colors.deepPurple;
      case 'week_off':
      case 'holiday':
        return Colors.blueGrey;
      case 'on_duty':
      case 'work_from_home':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  /// Eligible extra hours beyond scheduled hours per day.
  double get eligibleExtraHours {
    final extra = workedHours - hoursPerDay;
    return extra > 0 ? extra : 0.0;
  }

  static String? _cleanStr(dynamic val) {
    if (val == null || val == false) return null;
    final s = val.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'false' || s.toLowerCase() == 'null') return null;
    return s;
  }

  static double _toDouble(dynamic val, {double fallback = 0.0}) {
    if (val == null || val == false) return fallback;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? fallback;
  }

  static int _toInt(dynamic val, {int fallback = 0}) {
    if (val == null || val == false) return fallback;
    if (val is int) return val;
    return int.tryParse(val.toString()) ?? fallback;
  }
}
