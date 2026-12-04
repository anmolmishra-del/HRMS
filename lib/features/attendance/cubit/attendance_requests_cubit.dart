import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_app/core/utils/shared_pref.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_requests_state.dart';
import 'package:flutter_app/features/attendance/models/attendance_request_models.dart';
import 'package:flutter_app/network/odoo_service.dart';
import 'package:odoo_rpc/odoo_rpc.dart';

/// Cubit managing Grace, Attendance Regularisation, Overtime, and On-Duty requests
/// for both employees (create/submit/view) and managers/HR (approve/reject).
class AttendanceRequestsCubit extends Cubit<AttendanceRequestsState> {
  AttendanceRequestsCubit() : super(const AttendanceRequestsState());

  Future<({OdooService service, int empId})?> _getClient() async {
    final prefs = SharedPref();
    final sobj = await prefs.getObject('session');
    final baseUrl = await prefs.getString('baseUrl');
    final employeeData = await prefs.getObject('employee_data');
    if (sobj == null || baseUrl == null || employeeData == null) return null;

    final rawId = employeeData['id'];
    final empId = rawId is int ? rawId : int.tryParse(rawId.toString()) ?? 0;
    if (empId <= 0) return null;

    return (
      service: OdooService(baseUrl, session: OdooSession.fromJson(sobj)),
      empId: empId,
    );
  }

  /// Loads all request lists (My Requests + Pending Team Approvals).
  Future<void> fetchAllRequests() async {
    if (isClosed) return;
    emit(state.copyWith(status: AttendanceRequestsStatus.loading, clearMessages: true));

    final client = await _getClient();
    if (client == null) {
      emit(state.copyWith(
        status: AttendanceRequestsStatus.failure,
        errorMessage: 'Session expired. Please login again.',
      ));
      return;
    }

    try {
      final results = await Future.wait([
        client.service.fetchGraceRequests(employeeId: client.empId).catchError((_) => <Map<String, dynamic>>[]),
        client.service.fetchGraceRequests(employeeId: client.empId, teamApprovals: true).catchError((_) => <Map<String, dynamic>>[]),
        client.service.fetchRegularisationRequests(employeeId: client.empId).catchError((_) => <Map<String, dynamic>>[]),
        client.service.fetchRegularisationRequests(employeeId: client.empId, teamApprovals: true).catchError((_) => <Map<String, dynamic>>[]),
        client.service.fetchOvertimeRequests(employeeId: client.empId).catchError((_) => <Map<String, dynamic>>[]),
        client.service.fetchOvertimeRequests(employeeId: client.empId, teamApprovals: true).catchError((_) => <Map<String, dynamic>>[]),
        client.service.fetchOnDutyRequests(employeeId: client.empId).catchError((_) => <Map<String, dynamic>>[]),
        client.service.fetchOnDutyRequests(employeeId: client.empId, teamApprovals: true).catchError((_) => <Map<String, dynamic>>[]),
      ]);

      if (!isClosed) {
        emit(state.copyWith(
          status: AttendanceRequestsStatus.success,
          myGraceRequests: results[0].map(GraceRequestModel.fromJson).toList(),
          teamGraceRequests: results[1].map(GraceRequestModel.fromJson).toList(),
          myRegularisations: results[2].map(RegularisationRequestModel.fromJson).toList(),
          teamRegularisations: results[3].map(RegularisationRequestModel.fromJson).toList(),
          myOvertimeRequests: results[4].map(OvertimeRequestModel.fromJson).toList(),
          teamOvertimeRequests: results[5].map(OvertimeRequestModel.fromJson).toList(),
          myOnDutyRequests: results[6].map(OnDutyRequestModel.fromJson).toList(),
          teamOnDutyRequests: results[7].map(OnDutyRequestModel.fromJson).toList(),
        ));
      }
    } catch (e) {
      debugPrint('AttendanceRequestsCubit.fetchAllRequests error: $e');
      if (!isClosed) {
        emit(state.copyWith(
          status: AttendanceRequestsStatus.failure,
          errorMessage: _friendlyError(e),
        ));
      }
    } finally {
      client.service.close();
    }
  }

  Future<void> submitGraceRequest({
    required String requestType,
    required String attendanceDate,
    required String reason,
  }) async {
    await _runMutation('Grace request submitted.', (odoo, empId) async {
      await odoo.createAndSubmitGraceRequest(
        employeeId: empId,
        requestType: requestType,
        attendanceDate: attendanceDate,
        reason: reason,
      );
    });
  }

  Future<void> submitRegularisation({
    required String attendanceDate,
    required String checkInUtc,
    required String checkOutUtc,
    required String reason,
    bool isHalfDay = false,
    String? halfDayPeriod,
  }) async {
    await _runMutation('Regularisation request submitted.', (odoo, empId) async {
      await odoo.createAndSubmitRegularisation(
        employeeId: empId,
        attendanceDate: attendanceDate,
        checkInUtc: checkInUtc,
        checkOutUtc: checkOutUtc,
        reason: reason,
        isHalfDay: isHalfDay,
        halfDayPeriod: halfDayPeriod,
      );
    });
  }

  Future<void> submitOvertime({
    required String attendanceDate,
    required String reason,
    double? overtimeHours,
  }) async {
    await _runMutation('Overtime request submitted.', (odoo, empId) async {
      await odoo.createAndSubmitOvertimeRequest(
        employeeId: empId,
        attendanceDate: attendanceDate,
        reason: reason,
        overtimeHours: overtimeHours,
      );
    });
  }

  Future<void> submitOnDuty({
    required String startDateUtc,
    required String endDateUtc,
    required String reason,
  }) async {
    await _runMutation('On-Duty request submitted.', (odoo, empId) async {
      await odoo.createAndSubmitOnDuty(
        employeeId: empId,
        startDateUtc: startDateUtc,
        endDateUtc: endDateUtc,
        reason: reason,
      );
    });
  }

  Future<void> approveRequest(String model, int requestId) async {
    await _runMutation('Request approved.', (odoo, _) async {
      await odoo.approveAttendanceSubRequest(model, requestId);
    });
  }

  Future<void> rejectRequest({
    required String wizardField,
    required int requestId,
    required String rejectionReason,
  }) async {
    await _runMutation('Request rejected.', (odoo, _) async {
      await odoo.rejectAttendanceSubRequest(
        wizardField: wizardField,
        requestId: requestId,
        rejectionReason: rejectionReason,
      );
    });
  }

  Future<void> _runMutation(
    String successMsg,
    Future<void> Function(OdooService odoo, int empId) action,
  ) async {
    if (isClosed) return;
    emit(state.copyWith(status: AttendanceRequestsStatus.submitting, clearMessages: true));

    final client = await _getClient();
    if (client == null) {
      emit(state.copyWith(
        status: AttendanceRequestsStatus.failure,
        errorMessage: 'Session expired.',
      ));
      return;
    }

    try {
      await action(client.service, client.empId);
      if (!isClosed) {
        emit(state.copyWith(
          status: AttendanceRequestsStatus.submitted,
          successMessage: successMsg,
        ));
      }
      await fetchAllRequests();
    } catch (e) {
      debugPrint('AttendanceRequestsCubit mutation error: $e');
      if (!isClosed) {
        emit(state.copyWith(
          status: AttendanceRequestsStatus.failure,
          errorMessage: _friendlyError(e),
        ));
      }
    } finally {
      client.service.close();
    }
  }

  void clearMessages() {
    emit(state.copyWith(clearMessages: true));
  }

  String _friendlyError(Object e) {
    final str = e.toString();
    final matches = RegExp(r'message:\s*([^,\}\n]+)').allMatches(str).toList();
    if (matches.isNotEmpty) {
      // Prefer the inner ValidationError/UserError message over generic "Odoo Server Error"
      for (final m in matches.reversed) {
        final msg = m.group(1)?.trim() ?? '';
        if (msg.isNotEmpty && msg != 'Odoo Server Error') {
          return msg;
        }
      }
      return matches.last.group(1)?.trim() ?? str;
    }
    return str.replaceAll('Exception:', '').trim();
  }
}
