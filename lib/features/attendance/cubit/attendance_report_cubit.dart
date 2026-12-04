import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_app/core/utils/shared_pref.dart';
import 'package:flutter_app/features/attendance/models/attendance_analytics_model.dart';
import 'package:flutter_app/network/odoo_service.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'attendance_report_state.dart';

/// Cubit responsible for managing the Attendance Calendar & Report state.
class AttendanceReportCubit extends Cubit<AttendanceReportState> {
  AttendanceReportCubit() : super(_initialState());

  static AttendanceReportState _initialState() {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    return AttendanceReportState(
      viewMode: AttendanceViewMode.monthly,
      fromDate: monthStart,
      toDate: monthEnd.isAfter(now) ? now : monthEnd,
      selectedDate: now,
      focusedMonth: DateTime(now.year, now.month, 1),
    );
  }

  /// Fetches both `hr.attendance` punches and `attendance.grace.analytics` day statuses.
  Future<void> fetchReport() async {
    emit(state.copyWith(status: ReportStatus.loading));

    final prefs = SharedPref();
    final sobj = await prefs.getObject('session');
    final baseUrl = await prefs.getString('baseUrl');
    final employeeData = await prefs.getObject('employee_data');

    if (sobj == null || baseUrl == null || employeeData == null) {
      emit(state.copyWith(status: ReportStatus.failure, errorMessage: "Session info missing"));
      return;
    }

    final session = OdooSession.fromJson(sobj);
    final odooService = OdooService(baseUrl, session: session);

    try {
      final rawId = employeeData['id'];
      final int empId = rawId is int ? rawId : int.parse(rawId.toString());

      final results = await Future.wait([
        odooService.getAttendanceReport(
          employeeId: empId,
          fromDate: state.fromDate,
          toDate: state.toDate,
        ),
        odooService.fetchAttendanceAnalytics(
          employeeId: empId,
          fromDate: state.fromDate,
          toDate: state.toDate,
        ).catchError((e) {
          debugPrint('AttendanceReportCubit: analytics fallback warning: $e');
          return <Map<String, dynamic>>[];
        }),
      ]);

      final attendanceRecords = results[0];
      final analyticsRaw = results[1] as List<Map<String, dynamic>>;
      final Map<String, AttendanceAnalyticsDay> analyticsMap = {};
      for (final item in analyticsRaw) {
        final day = AttendanceAnalyticsDay.fromJson(item);
        if (day.date.isNotEmpty) {
          analyticsMap[day.date] = day;
        }
      }

      emit(state.copyWith(
        status: ReportStatus.success,
        records: attendanceRecords,
        analyticsByDate: analyticsMap,
      ));
    } catch (e) {
      debugPrint('AttendanceReportCubit Error: $e');
      emit(state.copyWith(status: ReportStatus.failure, errorMessage: e.toString()));
    } finally {
      odooService.close();
    }
  }

  /// Switches between Daily, Weekly, and Monthly calendar views.
  void setViewMode(AttendanceViewMode mode) {
    final anchor = state.selectedDate;
    DateTime from;
    DateTime to;

    switch (mode) {
      case AttendanceViewMode.daily:
        from = DateTime(anchor.year, anchor.month, anchor.day);
        to = from;
        break;
      case AttendanceViewMode.weekly:
        final weekday = anchor.weekday; // 1=Mon..7=Sun
        from = DateTime(anchor.year, anchor.month, anchor.day).subtract(Duration(days: weekday - 1));
        to = from.add(const Duration(days: 6));
        break;
      case AttendanceViewMode.monthly:
        from = DateTime(state.focusedMonth.year, state.focusedMonth.month, 1);
        to = DateTime(state.focusedMonth.year, state.focusedMonth.month + 1, 0);
        break;
    }

    emit(state.copyWith(viewMode: mode, fromDate: from, toDate: to));
    fetchReport();
  }

  /// Selects a specific day on the calendar.
  void selectDate(DateTime date) {
    if (state.viewMode == AttendanceViewMode.daily) {
      final d = DateTime(date.year, date.month, date.day);
      emit(state.copyWith(selectedDate: d, fromDate: d, toDate: d));
      fetchReport();
    } else {
      emit(state.copyWith(selectedDate: date));
    }
  }

  /// Moves the focused month forward or backward and reloads analytics.
  void changeMonth(int monthDelta) {
    final nextMonth = DateTime(state.focusedMonth.year, state.focusedMonth.month + monthDelta, 1);
    final from = DateTime(nextMonth.year, nextMonth.month, 1);
    final to = DateTime(nextMonth.year, nextMonth.month + 1, 0);
    emit(state.copyWith(
      focusedMonth: nextMonth,
      fromDate: from,
      toDate: to,
      selectedDate: from,
    ));
    fetchReport();
  }

  /// Updates the date range and triggers a fresh fetch.
  void updateDateRange(DateTime from, DateTime to) {
    emit(state.copyWith(fromDate: from, toDate: to));
    fetchReport();
  }
}
