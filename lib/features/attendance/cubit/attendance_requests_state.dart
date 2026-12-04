import 'package:equatable/equatable.dart';
import 'package:flutter_app/features/attendance/models/attendance_request_models.dart';

enum AttendanceRequestsStatus { initial, loading, submitting, success, submitted, failure }

class AttendanceRequestsState extends Equatable {
  final AttendanceRequestsStatus status;
  final List<GraceRequestModel> myGraceRequests;
  final List<GraceRequestModel> teamGraceRequests;
  final List<RegularisationRequestModel> myRegularisations;
  final List<RegularisationRequestModel> teamRegularisations;
  final List<OvertimeRequestModel> myOvertimeRequests;
  final List<OvertimeRequestModel> teamOvertimeRequests;
  final List<OnDutyRequestModel> myOnDutyRequests;
  final List<OnDutyRequestModel> teamOnDutyRequests;
  final String? errorMessage;
  final String? successMessage;

  const AttendanceRequestsState({
    this.status = AttendanceRequestsStatus.initial,
    this.myGraceRequests = const [],
    this.teamGraceRequests = const [],
    this.myRegularisations = const [],
    this.teamRegularisations = const [],
    this.myOvertimeRequests = const [],
    this.teamOvertimeRequests = const [],
    this.myOnDutyRequests = const [],
    this.teamOnDutyRequests = const [],
    this.errorMessage,
    this.successMessage,
  });

  AttendanceRequestsState copyWith({
    AttendanceRequestsStatus? status,
    List<GraceRequestModel>? myGraceRequests,
    List<GraceRequestModel>? teamGraceRequests,
    List<RegularisationRequestModel>? myRegularisations,
    List<RegularisationRequestModel>? teamRegularisations,
    List<OvertimeRequestModel>? myOvertimeRequests,
    List<OvertimeRequestModel>? teamOvertimeRequests,
    List<OnDutyRequestModel>? myOnDutyRequests,
    List<OnDutyRequestModel>? teamOnDutyRequests,
    String? errorMessage,
    String? successMessage,
    bool clearMessages = false,
  }) {
    return AttendanceRequestsState(
      status: status ?? this.status,
      myGraceRequests: myGraceRequests ?? this.myGraceRequests,
      teamGraceRequests: teamGraceRequests ?? this.teamGraceRequests,
      myRegularisations: myRegularisations ?? this.myRegularisations,
      teamRegularisations: teamRegularisations ?? this.teamRegularisations,
      myOvertimeRequests: myOvertimeRequests ?? this.myOvertimeRequests,
      teamOvertimeRequests: teamOvertimeRequests ?? this.teamOvertimeRequests,
      myOnDutyRequests: myOnDutyRequests ?? this.myOnDutyRequests,
      teamOnDutyRequests: teamOnDutyRequests ?? this.teamOnDutyRequests,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      successMessage: clearMessages ? null : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        myGraceRequests,
        teamGraceRequests,
        myRegularisations,
        teamRegularisations,
        myOvertimeRequests,
        teamOvertimeRequests,
        myOnDutyRequests,
        teamOnDutyRequests,
        errorMessage,
        successMessage,
      ];
}
