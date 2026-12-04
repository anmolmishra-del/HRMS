import 'package:flutter_app/core/models/odoo_models.dart';

/// Represents a single working schedule line from `resource.calendar.attendance`.
class ShiftAttendanceLine {
  final int id;
  final String name;
  final String dayofweek; // '0' (Mon) .. '6' (Sun)
  final double hourFrom;
  final double hourTo;
  final String dayPeriod; // 'morning', 'lunch', 'afternoon'
  final String workMode; // 'office', 'wfh'
  final String? weekType;

  const ShiftAttendanceLine({
    required this.id,
    required this.name,
    required this.dayofweek,
    required this.hourFrom,
    required this.hourTo,
    this.dayPeriod = 'morning',
    this.workMode = 'office',
    this.weekType,
  });

  factory ShiftAttendanceLine.fromJson(Map<String, dynamic> json) {
    return ShiftAttendanceLine(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      dayofweek: json['dayofweek']?.toString() ?? '0',
      hourFrom: _toDouble(json['hour_from']),
      hourTo: _toDouble(json['hour_to']),
      dayPeriod: json['day_period']?.toString() ?? 'morning',
      workMode: json['work_mode']?.toString() ?? 'office',
      weekType: json['week_type'] != null && json['week_type'] != false
          ? json['week_type'].toString()
          : null,
    );
  }

  /// Converts Odoo weekday ('0'=Mon..'6'=Sun) to Dart DateTime.weekday (1=Mon..7=Sun).
  int get dartWeekday => (int.tryParse(dayofweek) ?? 0) + 1;

  static double _toDouble(dynamic val) {
    if (val == null || val == false) return 0.0;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0.0;
  }
}

/// Represents a shift / working schedule from `resource.calendar`.
class ShiftCalendar {
  final int id;
  final String name;
  final double shiftStartTime;
  final double shiftEndTime;
  final double breakHours;
  final double hoursPerDay;
  final int lateLoginGracePeriod;
  final int earlyLogoutGracePeriod;
  final double minimumOvertimeHours;
  final bool flexibleHours;
  final String tz;
  final List<ShiftAttendanceLine> attendanceLines;

  const ShiftCalendar({
    required this.id,
    required this.name,
    this.shiftStartTime = 0.0,
    this.shiftEndTime = 0.0,
    this.breakHours = 0.0,
    this.hoursPerDay = 8.0,
    this.lateLoginGracePeriod = 15,
    this.earlyLogoutGracePeriod = 0,
    this.minimumOvertimeHours = 2.0,
    this.flexibleHours = false,
    this.tz = 'Asia/Kolkata',
    this.attendanceLines = const [],
  });

  factory ShiftCalendar.fromJson(
    Map<String, dynamic> json, {
    List<ShiftAttendanceLine> lines = const [],
  }) {
    return ShiftCalendar(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? 'Standard Shift',
      shiftStartTime: _toDouble(json['shift_start_time']),
      shiftEndTime: _toDouble(json['shift_end_time']),
      breakHours: _toDouble(json['break_hours']),
      hoursPerDay: _toDouble(json['hours_per_day'], fallback: 8.0),
      lateLoginGracePeriod: _toInt(json['late_login_grace_period'], fallback: 15),
      earlyLogoutGracePeriod: _toInt(json['early_logout_grace_period']),
      minimumOvertimeHours: _toDouble(json['minimum_overtime_hours'], fallback: 2.0),
      flexibleHours: json['flexible_hours'] == true,
      tz: json['tz']?.toString() ?? 'Asia/Kolkata',
      attendanceLines: lines,
    );
  }

  /// Formats decimal hours (e.g. 9.5 -> "09:30 AM") for clean UI display.
  static String formatDecimalHour(double decimalHour) {
    final normalized = decimalHour % 24;
    final totalMinutes = (normalized * 60).round();
    final h24 = (totalMinutes ~/ 60) % 24;
    final m = totalMinutes % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
    return '${h12.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} $period';
  }

  /// Returns formatted shift window for a given Dart weekday (1=Mon..7=Sun),
  /// falling back to `shiftStartTime`/`shiftEndTime` if weekday lines aren't loaded.
  String getShiftWindowForWeekday(int dartWeekday) {
    final dayLines = attendanceLines
        .where((l) => l.dartWeekday == dartWeekday && l.dayPeriod != 'lunch')
        .toList();
    if (dayLines.isNotEmpty) {
      dayLines.sort((a, b) => a.hourFrom.compareTo(b.hourFrom));
      return '${formatDecimalHour(dayLines.first.hourFrom)} - ${formatDecimalHour(dayLines.last.hourTo)}';
    }
    if (shiftStartTime > 0 || shiftEndTime > 0) {
      return '${formatDecimalHour(shiftStartTime)} - ${formatDecimalHour(shiftEndTime)}';
    }
    return 'Not Scheduled';
  }

  /// Returns true if the given Dart weekday (1=Mon..7=Sun) has working lines.
  bool isWorkingDay(DateTime date) {
    if (attendanceLines.isEmpty) {
      // Fallback: Mon-Fri when attendance lines are absent
      return date.weekday >= DateTime.monday && date.weekday <= DateTime.friday;
    }
    return attendanceLines.any(
      (l) => l.dartWeekday == date.weekday && l.dayPeriod != 'lunch',
    );
  }

  /// Returns first-half and second-half time slot labels for a given date.
  Map<String, String> getHalfDaySlots(DateTime date) {
    final dayLines = attendanceLines
        .where((l) => l.dartWeekday == date.weekday && l.dayPeriod != 'lunch')
        .toList();
    if (dayLines.isNotEmpty) {
      dayLines.sort((a, b) => a.hourFrom.compareTo(b.hourFrom));
      final morning = dayLines.where((l) => l.dayPeriod == 'morning').toList();
      final afternoon = dayLines.where((l) => l.dayPeriod == 'afternoon').toList();
      if (morning.isNotEmpty && afternoon.isNotEmpty) {
        return {
          'am': '${formatDecimalHour(morning.first.hourFrom)} - ${formatDecimalHour(morning.last.hourTo)}',
          'pm': '${formatDecimalHour(afternoon.first.hourFrom)} - ${formatDecimalHour(afternoon.last.hourTo)}',
        };
      }
      final start = dayLines.first.hourFrom;
      final end = dayLines.last.hourTo;
      final mid = start + ((end > start ? end - start : (24 - start + end)) / 2.0);
      return {
        'am': '${formatDecimalHour(start)} - ${formatDecimalHour(mid)}',
        'pm': '${formatDecimalHour(mid)} - ${formatDecimalHour(end)}',
      };
    }
    if (shiftStartTime > 0 || shiftEndTime > 0) {
      final span = shiftEndTime > shiftStartTime
          ? shiftEndTime - shiftStartTime
          : (24 - shiftStartTime + shiftEndTime);
      final mid = shiftStartTime + span / 2.0;
      return {
        'am': '${formatDecimalHour(shiftStartTime)} - ${formatDecimalHour(mid)}',
        'pm': '${formatDecimalHour(mid)} - ${formatDecimalHour(shiftEndTime)}',
      };
    }
    return {'am': 'First Half', 'pm': 'Second Half'};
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

/// Consolidated employee shift information from `hr.employee` + `resource.calendar`.
class EmployeeShiftInfo {
  final ManyToOne? resourceCalendarId;
  final List<int> availableCalendarIds;
  final String attendanceMode; // 'office', 'remote', 'hybrid', 'shift_based'
  final String workMode; // 'office', 'wfh'
  final String? profileShiftTiming;
  final String? profileShiftDisplay;
  final String? profileShiftHours;
  final ShiftCalendar? calendar;

  const EmployeeShiftInfo({
    this.resourceCalendarId,
    this.availableCalendarIds = const [],
    this.attendanceMode = 'office',
    this.workMode = 'office',
    this.profileShiftTiming,
    this.profileShiftDisplay,
    this.profileShiftHours,
    this.calendar,
  });

  String get displayShiftName =>
      profileShiftDisplay?.isNotEmpty == true
          ? profileShiftDisplay!
          : (calendar?.name ?? resourceCalendarId?.name ?? 'Standard Shift');

  String get displayTodayTiming {
    if (calendar != null) {
      final todayWindow = calendar!.getShiftWindowForWeekday(DateTime.now().weekday);
      if (todayWindow != 'Not Scheduled') return todayWindow;
    }
    if (profileShiftHours != null &&
        profileShiftHours!.isNotEmpty &&
        profileShiftHours!.toLowerCase() != 'false') {
      return profileShiftHours!;
    }
    if (profileShiftTiming != null &&
        profileShiftTiming!.isNotEmpty &&
        profileShiftTiming!.toLowerCase() != 'false') {
      return profileShiftTiming!;
    }
    return '09:00 AM - 06:00 PM';
  }
}
