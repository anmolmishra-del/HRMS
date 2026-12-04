import 'package:equatable/equatable.dart';
import 'package:flutter_app/features/attendance/models/attendance_analytics_model.dart';

/// Enum to track the status of the report fetching process.
enum ReportStatus { initial, loading, success, failure }

/// View modes for the Attendance Calendar & Report screen.
enum AttendanceViewMode { daily, weekly, monthly }

/// State class for the Attendance Report & Calendar View.
class AttendanceReportState extends Equatable {
  final ReportStatus status;
  final AttendanceViewMode viewMode;
  final DateTime fromDate;
  final DateTime toDate;
  final DateTime selectedDate;
  final DateTime focusedMonth;
  final List<dynamic> records; // Raw hr.attendance records
  final Map<String, AttendanceAnalyticsDay> analyticsByDate; // Keyed by yyyy-MM-dd
  final String? errorMessage;

  const AttendanceReportState({
    this.status = ReportStatus.initial,
    this.viewMode = AttendanceViewMode.monthly,
    required this.fromDate,
    required this.toDate,
    required this.selectedDate,
    required this.focusedMonth,
    this.records = const [],
    this.analyticsByDate = const {},
    this.errorMessage,
  });

  /// Helper method to create a new state with updated fields.
  AttendanceReportState copyWith({
    ReportStatus? status,
    AttendanceViewMode? viewMode,
    DateTime? fromDate,
    DateTime? toDate,
    DateTime? selectedDate,
    DateTime? focusedMonth,
    List<dynamic>? records,
    Map<String, AttendanceAnalyticsDay>? analyticsByDate,
    String? errorMessage,
  }) {
    return AttendanceReportState(
      status: status ?? this.status,
      viewMode: viewMode ?? this.viewMode,
      fromDate: fromDate ?? this.fromDate,
      toDate: toDate ?? this.toDate,
      selectedDate: selectedDate ?? this.selectedDate,
      focusedMonth: focusedMonth ?? this.focusedMonth,
      records: records ?? this.records,
      analyticsByDate: analyticsByDate ?? this.analyticsByDate,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        viewMode,
        fromDate,
        toDate,
        selectedDate,
        focusedMonth,
        records,
        analyticsByDate,
        errorMessage,
      ];
}
