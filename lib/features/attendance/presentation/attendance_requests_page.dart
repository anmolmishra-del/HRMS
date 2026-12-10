import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';
import 'package:flutter_app/core/utils/shared_pref.dart';
import 'package:flutter_app/core/widget/loading_overlay.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_requests_cubit.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_requests_state.dart';
import 'package:flutter_app/features/attendance/models/attendance_analytics_model.dart';
import 'package:flutter_app/features/attendance/models/attendance_request_models.dart';
import 'package:flutter_app/features/attendance/models/shift_models.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_app/network/odoo_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:odoo_rpc/odoo_rpc.dart';

/// Screen for Attendance Grace Requests (Late In / Early Out),
/// Attendance Regularisation, and Manager/HR Team Approvals.
class AttendanceRequestsPage extends StatefulWidget {
  final DateTime? initialDate;
  final int initialTab; // 0 = Grace, 1 = Regularisation, 2 = Approvals
  final String? initialGraceType; // 'late_checkin' | 'early_checkout'

  const AttendanceRequestsPage({
    super.key,
    this.initialDate,
    this.initialTab = 0,
    this.initialGraceType,
  });

  @override
  State<AttendanceRequestsPage> createState() => _AttendanceRequestsPageState();
}

class _AttendanceRequestsPageState extends State<AttendanceRequestsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late AttendanceRequestsCubit _cubit;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2, // Employee-side: Grace & Regularise (Approvals commented out)
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _cubit = AttendanceRequestsCubit()..fetchAllRequests();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocConsumer<AttendanceRequestsCubit, AttendanceRequestsState>(
        listener: (context, state) {
          if (state.status == AttendanceRequestsStatus.submitted &&
              state.successMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.successMessage!),
                backgroundColor: AppColors.successGreen,
              ),
            );
            _cubit.clearMessages();
          } else if (state.status == AttendanceRequestsStatus.failure &&
              state.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: AppColors.dangerRed,
              ),
            );
            _cubit.clearMessages();
          }
        },
        builder: (context, state) {
          final isCompact = ResponsiveUtil.isCompact(context);
          final pendingCount =
              state.teamGraceRequests.length + state.teamRegularisations.length;

          return LoadingOverlay(
            isLoading: state.status == AttendanceRequestsStatus.submitting,
            child: Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              body: Column(
                children: [
                  _buildHeader(context, pendingCount, isCompact),
                  Expanded(
                    child: SafeArea(
                      top: false,
                      left: false,
                      right: false,
                      child: ResponsiveUtil.buildConstrained(
                        context,
                        TabBarView(
                          controller: _tabController,
                          children: [
                            _GraceTab(
                              state: state,
                              initialDate: widget.initialDate,
                              initialGraceType: widget.initialGraceType,
                            ),
                            _RegularisationTab(
                              state: state,
                              initialDate: widget.initialDate,
                            ),
                            // _ApprovalsTab(state: state), // Commented out for employee-side
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, int pendingCount, bool isCompact) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.indigo, AppColors.brightBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        bottom: false,
        left: false,
        right: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            ResponsiveUtil.horizontalPadding(context),
            isCompact ? 6 : 10,
            ResponsiveUtil.horizontalPadding(context),
            16,
          ),
          child: Column(
            children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
              ),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.att_req_grace_reg_title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isCompact ? 16 : 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _cubit.fetchAllRequests(),
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              labelColor: AppColors.indigo,
              unselectedLabelColor: Colors.white,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              labelStyle: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: isCompact ? 11 : 12,
              ),
              tabs: [
                Tab(
                  child: Text(
                    AppLocalizations.of(context)!.att_req_tab_grace,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Tab(
                  child: Text(
                    AppLocalizations.of(context)!.att_req_tab_reg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // Tab(
                //   text: pendingCount > 0 ? 'Approvals ($pendingCount)' : 'Approvals',
                // ),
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

// =============================================================================
// TAB 1: GRACE REQUESTS (LATE IN / EARLY OUT)
// =============================================================================

class _GraceTab extends StatefulWidget {
  final AttendanceRequestsState state;
  final DateTime? initialDate;
  final String? initialGraceType;

  const _GraceTab({
    required this.state,
    this.initialDate,
    this.initialGraceType,
  });

  @override
  State<_GraceTab> createState() => _GraceTabState();
}

class _GraceTabState extends State<_GraceTab> {
  late DateTime _selectedDate;
  late String _requestType;
  final _reasonController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loadingDay = false;
  AttendanceAnalyticsDay? _dayAnalytics;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _requestType = widget.initialGraceType ?? 'late_checkin';
    _loadGraceDayDetails(_selectedDate);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadGraceDayDetails(DateTime date) async {
    if (mounted) setState(() => _loadingDay = true);
    try {
      final prefs = SharedPref();
      final sobj = await prefs.getObject('session');
      final baseUrl = await prefs.getString('baseUrl');
      final empData = await prefs.getObject('employee_data');
      if (sobj == null || baseUrl == null || empData == null) {
        if (mounted) setState(() => _loadingDay = false);
        return;
      }

      final empId = empData['id'] is int
          ? empData['id'] as int
          : int.tryParse(empData['id'].toString()) ?? 0;

      final odoo = OdooService(baseUrl, session: OdooSession.fromJson(sobj));
      try {
        final list = await odoo.fetchAttendanceAnalytics(
          employeeId: empId,
          fromDate: date,
          toDate: date,
        );
        if (mounted) {
          setState(() {
            _dayAnalytics = list.isNotEmpty
                ? AttendanceAnalyticsDay.fromJson(list.first)
                : null;
            _loadingDay = false;
          });
        }
      } finally {
        odoo.close();
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDay = false);
    }
  }

  String _fmtMinsFromMidnight(double mins) {
    if (mins <= 0) return '--';
    final total = mins.round();
    final h24 = (total ~/ 60) % 24;
    final m = total % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
    return '${h12.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} $period';
  }

  String _fmtUtcTime(String? utcStr) {
    if (utcStr == null || utcStr.isEmpty) return '--';
    try {
      final dt = DateTime.parse('${utcStr.replaceAll(' ', 'T')}Z').toLocal();
      return DateFormat('hh:mm a').format(dt);
    } catch (_) {
      return utcStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = ResponsiveUtil.horizontalPadding(context);
    return RefreshIndicator(
      onRefresh: () => context.read<AttendanceRequestsCubit>().fetchAllRequests(),
      child: ListView(
        padding: EdgeInsets.all(pad),
        children: [
          _buildGraceDetailsCard(context),
          const SizedBox(height: 14),
          _buildGraceForm(context),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context)!.att_req_my_grace_requests,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          if (widget.state.status == AttendanceRequestsStatus.loading &&
              widget.state.myGraceRequests.isEmpty)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (widget.state.myGraceRequests.isEmpty)
            _emptyBox(context, AppLocalizations.of(context)!.att_req_no_grace_requests)
          else
            ...widget.state.myGraceRequests.map((req) => _GraceCard(request: req)),
        ],
      ),
    );
  }

  Widget _buildGraceDetailsCard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final d = _dayAnalytics;
    final isLateType = _requestType == 'late_checkin';
    final isEligible = d == null
        ? false
        : (isLateType
            ? d.lateMinutes > d.applicableLateGrace
            : d.earlyOutMinutes > d.applicableEarlyGrace);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.att_req_grace_details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isEligible ? AppColors.successGreen : AppColors.orange)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _loadingDay
                        ? l10n.att_req_checking
                        : (isEligible ? l10n.att_req_eligible : l10n.att_req_not_eligible),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isEligible ? AppColors.successGreen : AppColors.orange,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_loadingDay) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(minHeight: 2),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _GraceDetailItem(
                  isLateType ? l10n.att_req_expected_in : l10n.att_req_expected_out,
                  d == null
                      ? '--'
                      : _fmtMinsFromMidnight(
                          isLateType ? d.expectedCheckIn : d.expectedCheckOut,
                        ),
                ),
              ),
              Expanded(
                child: _GraceDetailItem(
                  isLateType ? l10n.att_req_actual_in : l10n.att_req_actual_out,
                  _fmtUtcTime(isLateType ? d?.minCheckIn : d?.maxCheckOut),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _GraceDetailItem(
                  isLateType ? l10n.att_req_late_duration : l10n.att_req_early_out_duration,
                  d == null
                      ? '--'
                      : (isLateType
                          ? (d.lateTime ?? '${d.lateMinutes.round()}m')
                          : (d.earlyOutTime ?? '${d.earlyOutMinutes.round()}m')),
                  highlight: isEligible ? AppColors.orange : null,
                ),
              ),
              Expanded(
                child: _GraceDetailItem(
                  l10n.att_req_grace_period,
                  d == null
                      ? '--'
                      : '${isLateType ? d.applicableLateGrace : d.applicableEarlyGrace} mins',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGraceForm(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final selectedDateKey = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final existingGrace = widget.state.myGraceRequests
        .where(
          (r) =>
              r.attendanceDate == selectedDateKey &&
              r.requestType == _requestType,
        )
        .firstOrNull;
    final d = _dayAnalytics;
    final isLateType = _requestType == 'late_checkin';
    final isEligible = d == null
        ? false
        : (isLateType
            ? d.lateMinutes > d.applicableLateGrace
            : d.earlyOutMinutes > d.applicableEarlyGrace);

    String? blockMessage;
    if (existingGrace != null) {
      final typeLabel = existingGrace.requestType == 'late_checkin'
          ? l10n.att_req_late_in
          : l10n.att_req_early_out;
      blockMessage = l10n.att_req_grace_dup_msg(
        typeLabel,
        selectedDateKey,
        _localizedRegStatus(l10n, existingGrace.state),
      );
    } else if (!_loadingDay && !isEligible) {
      blockMessage = d == null
          ? l10n.att_req_grace_unable_verify(selectedDateKey)
          : (isLateType
              ? l10n.att_req_grace_late_not_eligible(
                  d.lateMinutes.toString(),
                  d.applicableLateGrace.toString(),
                )
              : l10n.att_req_grace_early_not_eligible(
                  d.earlyOutMinutes.toString(),
                  d.applicableEarlyGrace.toString(),
                ));
    }

    final canSubmit = existingGrace == null && !_loadingDay && isEligible;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.att_req_apply_grace_title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ChoicePill(
                    label: l10n.att_req_late_in,
                    selected: _requestType == 'late_checkin',
                    onTap: () => setState(() => _requestType = 'late_checkin'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ChoicePill(
                    label: l10n.att_req_early_out,
                    selected: _requestType == 'early_checkout',
                    onTap: () => setState(() => _requestType = 'early_checkout'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _DatePickerField(
              label: l10n.att_req_attendance_date,
              date: _selectedDate,
              onPicked: (d) {
                setState(() => _selectedDate = d);
                _loadGraceDayDetails(d);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reasonController,
              maxLines: 2,
              decoration: _inputDecoration(context, l10n.att_req_grace_reason_hint),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? l10n.att_req_reason_required : null,
            ),
            if (blockMessage != null) ...[
              const SizedBox(height: 12),
              _ValidationBanner(
                message: blockMessage,
                isDuplicate: existingGrace != null,
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      canSubmit ? AppColors.indigo : Colors.grey.shade400,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  disabledForegroundColor: Colors.grey.shade600,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: canSubmit
                    ? () {
                        if (_formKey.currentState!.validate()) {
                          context.read<AttendanceRequestsCubit>().submitGraceRequest(
                                requestType: _requestType,
                                attendanceDate: selectedDateKey,
                                reason: _reasonController.text.trim(),
                              );
                          _reasonController.clear();
                        }
                      }
                    : null,
                child: Text(
                  existingGrace != null
                      ? l10n.att_req_already_applied
                      : (_loadingDay ? l10n.att_req_checking_eligibility : l10n.att_req_submit_grace),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// TAB 2: ATTENDANCE REGULARISATION
// =============================================================================

class _RegularisationTab extends StatefulWidget {
  final AttendanceRequestsState state;
  final DateTime? initialDate;

  const _RegularisationTab({required this.state, this.initialDate});

  @override
  State<_RegularisationTab> createState() => _RegularisationTabState();
}

class _RegularisationTabState extends State<_RegularisationTab> {
  late DateTime _selectedDate;
  TimeOfDay _checkInTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _checkOutTime = const TimeOfDay(hour: 18, minute: 0);
  bool _isHalfDay = false;
  String _halfDayPeriod = 'first_half';
  final _reasonController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  ShiftCalendar? _shiftCalendar;
  String? _shiftWindowLabel;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _loadShiftBoundsForDate(_selectedDate);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  TimeOfDay _decimalHourToTimeOfDay(double decimalHour) {
    final normalized = decimalHour % 24;
    final totalMinutes = (normalized * 60).round();
    return TimeOfDay(hour: (totalMinutes ~/ 60) % 24, minute: totalMinutes % 60);
  }

  void _applyShiftBoundsToPickers() {
    if (_shiftCalendar == null) return;
    final cal = _shiftCalendar!;
    final dayLines = cal.attendanceLines
        .where((l) => l.dartWeekday == _selectedDate.weekday && l.dayPeriod != 'lunch')
        .toList();

    double startHour = cal.shiftStartTime;
    double endHour = cal.shiftEndTime;
    if (dayLines.isNotEmpty) {
      dayLines.sort((a, b) => a.hourFrom.compareTo(b.hourFrom));
      startHour = dayLines.first.hourFrom;
      endHour = dayLines.last.hourTo;
    }
    if (startHour <= 0 && endHour <= 0) return;

    final span = endHour > startHour ? endHour - startHour : (24 - startHour + endHour);
    final midHour = startHour + span / 2.0;

    setState(() {
      _shiftWindowLabel =
          '${ShiftCalendar.formatDecimalHour(startHour)} - ${ShiftCalendar.formatDecimalHour(endHour)}';
      if (_isHalfDay) {
        if (_halfDayPeriod == 'first_half') {
          _checkInTime = _decimalHourToTimeOfDay(startHour);
          _checkOutTime = _decimalHourToTimeOfDay(midHour);
        } else {
          _checkInTime = _decimalHourToTimeOfDay(midHour);
          _checkOutTime = _decimalHourToTimeOfDay(endHour);
        }
      } else {
        _checkInTime = _decimalHourToTimeOfDay(startHour);
        _checkOutTime = _decimalHourToTimeOfDay(endHour);
      }
    });
  }

  Future<void> _loadShiftBoundsForDate(DateTime date) async {
    try {
      final prefs = SharedPref();
      final sobj = await prefs.getObject('session');
      final baseUrl = await prefs.getString('baseUrl');
      final employeeData = await prefs.getObject('employee_data');
      if (sobj == null || baseUrl == null || employeeData == null) return;

      final empId = employeeData['id'] is int
          ? employeeData['id'] as int
          : int.tryParse(employeeData['id'].toString()) ?? 0;

      final odoo = OdooService(baseUrl, session: OdooSession.fromJson(sobj));
      try {
        final rawShift = await odoo.fetchEmployeeShiftRaw(empId);
        if (rawShift['calendar_detail'] is Map<String, dynamic>) {
          final calMap = rawShift['calendar_detail'] as Map<String, dynamic>;
          final lines = (calMap['attendance_lines'] as List? ?? [])
              .whereType<Map>()
              .map((l) => ShiftAttendanceLine.fromJson(Map<String, dynamic>.from(l)))
              .toList();
          _shiftCalendar = ShiftCalendar.fromJson(calMap, lines: lines);
          if (mounted) _applyShiftBoundsToPickers();
        }
      } finally {
        odoo.close();
      }
    } catch (_) {}
  }

  String _toOdooUtc(DateTime date, TimeOfDay tod) {
    final local = DateTime(date.year, date.month, date.day, tod.hour, tod.minute);
    return local.toUtc().toIso8601String().replaceAll('T', ' ').substring(0, 19);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pad = ResponsiveUtil.horizontalPadding(context);
    final selectedDateKey = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final checkInMinutes = _checkInTime.hour * 60 + _checkInTime.minute;
    final checkOutMinutes = _checkOutTime.hour * 60 + _checkOutTime.minute;
    final isInvalidTimeOrder = checkOutMinutes <= checkInMinutes;

    final duplicateReg = widget.state.myRegularisations.where((r) {
      if (r.attendanceDate != selectedDateKey) return false;
      if (r.state.toLowerCase() == 'rejected') return false;
      if (!_isHalfDay || !r.isHalfDay) return true;
      return r.halfDayPeriod == _halfDayPeriod;
    }).firstOrNull;

    String? blockMessage;
    if (isInvalidTimeOrder) {
      blockMessage = l10n.att_req_reg_invalid_time;
    } else if (duplicateReg != null) {
      final scopeLabel = !duplicateReg.isHalfDay
          ? l10n.att_req_full_day
          : (duplicateReg.halfDayPeriod == 'second_half'
              ? l10n.att_req_second_half
              : l10n.att_req_first_half);
      blockMessage = l10n.att_req_reg_dup_msg(
        scopeLabel,
        selectedDateKey,
        _localizedRegStatus(l10n, duplicateReg.state),
      );
    }

    final canSubmit = !isInvalidTimeOrder && duplicateReg == null;

    return RefreshIndicator(
      onRefresh: () => context.read<AttendanceRequestsCubit>().fetchAllRequests(),
      child: ListView(
        padding: EdgeInsets.all(pad),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(context),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.att_req_apply_reg_title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  _DatePickerField(
                    label: l10n.att_req_attendance_date,
                    date: _selectedDate,
                    onPicked: (d) {
                      setState(() => _selectedDate = d);
                      _applyShiftBoundsToPickers();
                    },
                  ),
                  if (_shiftWindowLabel != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Scheduled Shift: $_shiftWindowLabel',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.indigo,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _TimePickerField(
                          label: l10n.att_req_check_in,
                          time: _checkInTime,
                          onPicked: (t) => setState(() => _checkInTime = t),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _TimePickerField(
                          label: l10n.att_req_check_out,
                          time: _checkOutTime,
                          onPicked: (t) => setState(() => _checkOutTime = t),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.att_req_half_day,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        l10n.att_req_half_day_sub,
                        style: const TextStyle(fontSize: 11),
                      ),
                      value: _isHalfDay,
                      activeThumbColor: AppColors.indigo,
                      onChanged: (v) {
                        setState(() => _isHalfDay = v);
                        _applyShiftBoundsToPickers();
                      },
                    ),
                  ),
                  if (_isHalfDay) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _ChoicePill(
                            label: l10n.att_req_first_half,
                            selected: _halfDayPeriod == 'first_half',
                            onTap: () {
                              setState(() => _halfDayPeriod = 'first_half');
                              _applyShiftBoundsToPickers();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ChoicePill(
                            label: l10n.att_req_second_half,
                            selected: _halfDayPeriod == 'second_half',
                            onTap: () {
                              setState(() => _halfDayPeriod = 'second_half');
                              _applyShiftBoundsToPickers();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _reasonController,
                    maxLines: 2,
                    decoration: _inputDecoration(context, l10n.att_req_reg_reason_hint),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? l10n.att_req_reason_required : null,
                  ),
                  if (blockMessage != null) ...[
                    const SizedBox(height: 12),
                    _ValidationBanner(
                      message: blockMessage,
                      isDuplicate: duplicateReg != null,
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            canSubmit ? AppColors.indigo : Colors.grey.shade400,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.grey.shade300,
                        disabledForegroundColor: Colors.grey.shade600,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: canSubmit
                          ? () {
                              if (_formKey.currentState!.validate()) {
                                context.read<AttendanceRequestsCubit>().submitRegularisation(
                                      attendanceDate: selectedDateKey,
                                      checkInUtc: _toOdooUtc(_selectedDate, _checkInTime),
                                      checkOutUtc: _toOdooUtc(_selectedDate, _checkOutTime),
                                      reason: _reasonController.text.trim(),
                                      isHalfDay: _isHalfDay,
                                      halfDayPeriod: _isHalfDay ? _halfDayPeriod : null,
                                    );
                                _reasonController.clear();
                              }
                            }
                          : null,
                      child: Text(
                        duplicateReg != null
                            ? l10n.att_req_already_applied
                            : l10n.att_req_submit_reg,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.att_req_my_reg_requests,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          if (widget.state.status == AttendanceRequestsStatus.loading &&
              widget.state.myRegularisations.isEmpty)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (widget.state.myRegularisations.isEmpty)
            _emptyBox(context, l10n.att_req_no_reg_requests)
          else
            ...widget.state.myRegularisations
                .map((req) => _RegularisationCard(request: req)),
        ],
      ),
    );
  }
}

// =============================================================================
// TAB 3: MANAGER / HR APPROVALS
// =============================================================================

class _ApprovalsTab extends StatelessWidget {
  final AttendanceRequestsState state;
  const _ApprovalsTab({required this.state});

  Future<void> _showRejectDialog(
    BuildContext context, {
    required String wizardField,
    required int requestId,
  }) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Request'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Enter rejection reason...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed, foregroundColor: Colors.white),
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (reason != null && context.mounted) {
      context.read<AttendanceRequestsCubit>().rejectRequest(
            wizardField: wizardField,
            requestId: requestId,
            rejectionReason: reason,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = ResponsiveUtil.horizontalPadding(context);
    final hasAny = state.teamGraceRequests.isNotEmpty ||
        state.teamRegularisations.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () => context.read<AttendanceRequestsCubit>().fetchAllRequests(),
      child: ListView(
        padding: EdgeInsets.all(pad),
        children: [
          if (!hasAny)
            _emptyBox(context, 'No pending Grace or Regularisation approvals.')
          else ...[
            if (state.teamGraceRequests.isNotEmpty) ...[
              const Text('Pending Grace Requests', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              ...state.teamGraceRequests.map(
                (req) => _GraceCard(
                  request: req,
                  showActions: true,
                  onApprove: () => context
                      .read<AttendanceRequestsCubit>()
                      .approveRequest('attendance.grace.late.request', req.id),
                  onReject: () => _showRejectDialog(
                    context,
                    wizardField: 'late_request_id',
                    requestId: req.id,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (state.teamRegularisations.isNotEmpty) ...[
              const Text('Pending Regularisations', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              ...state.teamRegularisations.map(
                (req) => _RegularisationCard(
                  request: req,
                  showActions: true,
                  onApprove: () => context
                      .read<AttendanceRequestsCubit>()
                      .approveRequest('attendance.grace.request', req.id),
                  onReject: () => _showRejectDialog(
                    context,
                    wizardField: 'attendance_request_id',
                    requestId: req.id,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// SHARED UI CARDS & INPUT HELPERS
// =============================================================================

class _GraceCard extends StatelessWidget {
  final GraceRequestModel request;
  final bool showActions;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  const _GraceCard({
    required this.request,
    this.showActions = false,
    this.onApprove,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  showActions
                      ? '${request.employeeId?.name ?? 'Employee'} • ${request.typeLabel}'
                      : request.typeLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              _StateBadge(state: request.state),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Date: ${request.attendanceDate} • ${request.requestMinutes.toStringAsFixed(0)} mins (Grace: ${request.applicableGracePeriod}m)',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
          ),
          if (request.reason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(request.reason, style: const TextStyle(fontSize: 12)),
          ],
          if (request.rejectionReason != null) ...[
            const SizedBox(height: 6),
            Text(
              'Rejected: ${request.rejectionReason}',
              style: const TextStyle(fontSize: 11, color: AppColors.dangerRed),
            ),
          ],
          if (showActions) ...[
            const SizedBox(height: 10),
            _ApprovalButtons(onApprove: onApprove, onReject: onReject),
          ],
        ],
      ),
    );
  }
}

class _RegularisationCard extends StatelessWidget {
  final RegularisationRequestModel request;
  final bool showActions;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  const _RegularisationCard({
    required this.request,
    this.showActions = false,
    this.onApprove,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  showActions
                      ? '${request.employeeId?.name ?? 'Employee'} • ${request.attendanceDate}'
                      : 'Date: ${request.attendanceDate}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              _StateBadge(state: request.state),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            request.isHalfDay
                ? 'Half Day (${request.halfDayPeriod == 'second_half' ? 'Second Half' : 'First Half'})'
                : 'Full Day Regularisation',
            style: const TextStyle(fontSize: 12, color: AppColors.indigo, fontWeight: FontWeight.w600),
          ),
          if (request.reason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(request.reason, style: const TextStyle(fontSize: 12)),
          ],
          if (request.rejectionReason != null) ...[
            const SizedBox(height: 6),
            Text(
              'Rejected: ${request.rejectionReason}',
              style: const TextStyle(fontSize: 11, color: AppColors.dangerRed),
            ),
          ],
          if (showActions) ...[
            const SizedBox(height: 10),
            _ApprovalButtons(onApprove: onApprove, onReject: onReject),
          ],
        ],
      ),
    );
  }
}

class _ApprovalButtons extends StatelessWidget {
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  const _ApprovalButtons({this.onApprove, this.onReject});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.dangerRed,
              side: const BorderSide(color: AppColors.dangerRed),
            ),
            onPressed: onReject,
            icon: const Icon(Icons.close_rounded, size: 16),
            label: const Text('Reject'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.successGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: onApprove,
            icon: const Icon(Icons.check_rounded, size: 16),
            label: const Text('Approve'),
          ),
        ),
      ],
    );
  }
}

class _StateBadge extends StatelessWidget {
  final String state;
  const _StateBadge({required this.state});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    Color color;
    switch (state) {
      case 'approved':
        color = AppColors.successGreen;
        break;
      case 'rejected':
        color = AppColors.dangerRed;
        break;
      case 'submitted':
        color = AppColors.orange;
        break;
      default:
        color = Colors.grey;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        _localizedRegStatus(l10n, state),
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}

String _localizedRegStatus(AppLocalizations l10n, String state) {
  switch (state.toLowerCase()) {
    case 'approved':
      return l10n.att_req_status_approved;
    case 'rejected':
      return l10n.att_req_status_rejected;
    case 'submitted':
      return l10n.att_req_status_pending;
    case 'canceled':
      return l10n.att_req_status_canceled;
    case 'draft':
      return l10n.att_req_status_draft;
    default:
      return state.toUpperCase();
  }
}

class _GraceDetailItem extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlight;
  const _GraceDetailItem(this.label, this.value, {this.highlight});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: highlight ?? Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ChoicePill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.indigo : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.indigo : Colors.grey.shade300,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.white : Theme.of(context).colorScheme.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  final String label;
  final DateTime date;
  final ValueChanged<DateTime> onPicked;
  const _DatePickerField({required this.label, required this.date, required this.onPicked});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime.now().subtract(const Duration(days: 90)),
          lastDate: DateTime.now().add(const Duration(days: 30)),
        );
        if (picked != null) onPicked(picked);
      },
      child: InputDecorator(
        decoration: _inputDecoration(context, label),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                DateFormat('dd MMM yyyy').format(date),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.indigo),
          ],
        ),
      ),
    );
  }
}

class _TimePickerField extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final ValueChanged<TimeOfDay> onPicked;
  const _TimePickerField({required this.label, required this.time, required this.onPicked});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final picked = await showTimePicker(context: context, initialTime: time);
        if (picked != null) onPicked(picked);
      },
      child: InputDecorator(
        decoration: _inputDecoration(context, label),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(time.format(context), overflow: TextOverflow.ellipsis),
            ),
            const Icon(Icons.access_time_rounded, size: 16, color: AppColors.indigo),
          ],
        ),
      ),
    );
  }
}

BoxDecoration _cardDecoration(BuildContext context) {
  return BoxDecoration(
    color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
    borderRadius: BorderRadius.circular(20),
    boxShadow: [
      BoxShadow(
        color: Theme.of(context).shadowColor.withValues(alpha: 0.05),
        blurRadius: 10,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

InputDecoration _inputDecoration(BuildContext context, String label) {
  return InputDecoration(
    labelText: label,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  );
}

Widget _emptyBox(BuildContext context, String text) {
  return Container(
    padding: const EdgeInsets.all(24),
    alignment: Alignment.center,
    decoration: _cardDecoration(context),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
    ),
  );
}

class _ValidationBanner extends StatelessWidget {
  final String message;
  final bool isDuplicate;

  const _ValidationBanner({
    required this.message,
    this.isDuplicate = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDuplicate ? const Color(0xFFB45309) : const Color(0xFFDC2626);
    final bg = isDuplicate ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isDuplicate ? Icons.info_outline_rounded : Icons.error_outline_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: color,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
