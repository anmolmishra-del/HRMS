import 'package:flutter_app/core/models/odoo_models.dart';

/// Model for `attendance.grace.late.request` (Late In / Early Out Grace Request).
class GraceRequestModel {
  final int id;
  final String requestType; // 'late_checkin' | 'early_checkout'
  final ManyToOne? employeeId;
  final String attendanceDate;
  final String? checkIn;
  final String? checkOut;
  final double workedHours;
  final double requestMinutes;
  final int applicableGracePeriod;
  final String reason;
  final String? rejectionReason;
  final String? statusMessage;
  final ManyToOne? responsibleApproverId;
  final String state; // draft, submitted, approved, rejected

  const GraceRequestModel({
    required this.id,
    required this.requestType,
    this.employeeId,
    required this.attendanceDate,
    this.checkIn,
    this.checkOut,
    this.workedHours = 0.0,
    this.requestMinutes = 0.0,
    this.applicableGracePeriod = 15,
    this.reason = '',
    this.rejectionReason,
    this.statusMessage,
    this.responsibleApproverId,
    this.state = 'draft',
  });

  factory GraceRequestModel.fromJson(Map<String, dynamic> json) {
    return GraceRequestModel(
      id: _toInt(json['id']),
      requestType: json['request_type']?.toString() ?? 'late_checkin',
      employeeId: ManyToOne.tryParse(json['employee_id']),
      attendanceDate: json['attendance_date']?.toString() ?? '',
      checkIn: _clean(json['check_in']),
      checkOut: _clean(json['check_out']),
      workedHours: _toDouble(json['worked_hours']),
      requestMinutes: _toDouble(json['request_minutes']),
      applicableGracePeriod: _toInt(json['applicable_grace_period'], fallback: 15),
      reason: _clean(json['reason']) ?? '',
      rejectionReason: _clean(json['rejection_reason']),
      statusMessage: _clean(json['status_message']),
      responsibleApproverId: ManyToOne.tryParse(json['responsible_approver_id']),
      state: json['state']?.toString() ?? 'draft',
    );
  }

  String get typeLabel =>
      requestType == 'early_checkout' ? 'Early Check-Out' : 'Late Check-In';
}

/// Model for `attendance.grace.request` (Attendance Regularisation).
class RegularisationRequestModel {
  final int id;
  final ManyToOne? employeeId;
  final String attendanceDate;
  final String? checkIn;
  final String? checkOut;
  final bool isHalfDay;
  final String? halfDayPeriod; // 'first_half' | 'second_half'
  final String reason;
  final String? rejectionReason;
  final ManyToOne? shiftId;
  final String? shiftSource;
  final ManyToOne? responsibleApproverId;
  final bool isApprover;
  final String state; // draft, submitted, approved, rejected

  const RegularisationRequestModel({
    required this.id,
    this.employeeId,
    required this.attendanceDate,
    this.checkIn,
    this.checkOut,
    this.isHalfDay = false,
    this.halfDayPeriod,
    this.reason = '',
    this.rejectionReason,
    this.shiftId,
    this.shiftSource,
    this.responsibleApproverId,
    this.isApprover = false,
    this.state = 'draft',
  });

  factory RegularisationRequestModel.fromJson(Map<String, dynamic> json) {
    return RegularisationRequestModel(
      id: _toInt(json['id']),
      employeeId: ManyToOne.tryParse(json['employee_id']),
      attendanceDate: json['attendance_date']?.toString() ?? '',
      checkIn: _clean(json['check_in']),
      checkOut: _clean(json['check_out']),
      isHalfDay: json['is_half_day'] == true,
      halfDayPeriod: _clean(json['half_day_period']),
      reason: _clean(json['reason']) ?? '',
      rejectionReason: _clean(json['rejection_reason']),
      shiftId: ManyToOne.tryParse(json['shift_id']),
      shiftSource: _clean(json['shift_source']),
      responsibleApproverId: ManyToOne.tryParse(json['responsible_approver_id']),
      isApprover: json['is_approver'] == true,
      state: json['state']?.toString() ?? 'draft',
    );
  }
}

/// Model for `attendance.grace.overtime.request` (Extra Hours OT Request).
class OvertimeRequestModel {
  final int id;
  final ManyToOne? employeeId;
  final String attendanceDate;
  final String? checkIn;
  final String? checkOut;
  final double workedHours;
  final double hoursPerDay;
  final double allowedOtLimit;
  final double applicableMinimumOtHours;
  final double overtimeHours;
  final String reason;
  final ManyToOne? responsibleApproverId;
  final String? rejectionReason;
  final bool isApprover;
  final String state; // draft, submitted, approved, rejected

  const OvertimeRequestModel({
    required this.id,
    this.employeeId,
    required this.attendanceDate,
    this.checkIn,
    this.checkOut,
    this.workedHours = 0.0,
    this.hoursPerDay = 8.0,
    this.allowedOtLimit = 10.0,
    this.applicableMinimumOtHours = 2.0,
    this.overtimeHours = 0.0,
    this.reason = '',
    this.responsibleApproverId,
    this.rejectionReason,
    this.isApprover = false,
    this.state = 'draft',
  });

  factory OvertimeRequestModel.fromJson(Map<String, dynamic> json) {
    return OvertimeRequestModel(
      id: _toInt(json['id']),
      employeeId: ManyToOne.tryParse(json['employee_id']),
      attendanceDate: json['attendance_date']?.toString() ?? '',
      checkIn: _clean(json['check_in']),
      checkOut: _clean(json['check_out']),
      workedHours: _toDouble(json['worked_hours']),
      hoursPerDay: _toDouble(json['hours_per_day'], fallback: 8.0),
      allowedOtLimit: _toDouble(json['allowed_ot_limit'], fallback: 10.0),
      applicableMinimumOtHours: _toDouble(json['applicable_minimum_ot_hours'], fallback: 2.0),
      overtimeHours: _toDouble(json['overtime_hours']),
      reason: _clean(json['reason']) ?? '',
      responsibleApproverId: ManyToOne.tryParse(json['responsible_approver_id']),
      rejectionReason: _clean(json['rejection_reason']),
      isApprover: json['is_approver'] == true,
      state: json['state']?.toString() ?? 'draft',
    );
  }
}

/// Model for `on.duty.form` (On-Duty Request).
class OnDutyRequestModel {
  final int id;
  final String uniqueId;
  final ManyToOne? employeeId;
  final ManyToOne? departmentId;
  final String startDate;
  final String endDate;
  final String reason;
  final String? rejectionReason;
  final String state; // draft, submitted, approved, rejected, canceled

  const OnDutyRequestModel({
    required this.id,
    this.uniqueId = '/',
    this.employeeId,
    this.departmentId,
    required this.startDate,
    required this.endDate,
    this.reason = '',
    this.rejectionReason,
    this.state = 'draft',
  });

  factory OnDutyRequestModel.fromJson(Map<String, dynamic> json) {
    return OnDutyRequestModel(
      id: _toInt(json['id']),
      uniqueId: _clean(json['unique_id']) ?? '/',
      employeeId: ManyToOne.tryParse(json['employee_id']),
      departmentId: ManyToOne.tryParse(json['department_id']),
      startDate: _clean(json['start_date']) ?? '',
      endDate: _clean(json['end_date']) ?? '',
      reason: _clean(json['reason']) ?? '',
      rejectionReason: _clean(json['rejection_reason']),
      state: json['state']?.toString() ?? 'draft',
    );
  }
}

String? _clean(dynamic val) {
  if (val == null || val == false) return null;
  final s = val.toString().trim();
  if (s.isEmpty || s.toLowerCase() == 'false' || s.toLowerCase() == 'null') return null;
  return s;
}

int _toInt(dynamic val, {int fallback = 0}) {
  if (val == null || val == false) return fallback;
  if (val is int) return val;
  return int.tryParse(val.toString()) ?? fallback;
}

double _toDouble(dynamic val, {double fallback = 0.0}) {
  if (val == null || val == false) return fallback;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString()) ?? fallback;
}
