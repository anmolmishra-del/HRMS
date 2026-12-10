import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';
import 'package:flutter_app/core/utils/shared_pref.dart';
import 'package:flutter_app/core/widget/loading_overlay.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_requests_cubit.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_requests_state.dart';
import 'package:flutter_app/features/attendance/models/attendance_analytics_model.dart';
import 'package:flutter_app/features/attendance/models/attendance_request_models.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_app/network/odoo_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:odoo_rpc/odoo_rpc.dart';

/// Screen for Extra Hours Overtime (OT) Applications, On-Duty Requests,
/// and Manager/HR Approvals.
class OvertimeOnDutyPage extends StatefulWidget {
  final DateTime? initialDate;
  final int initialTab; // 0 = Overtime, 1 = On-Duty, 2 = Approvals
  final double? eligibleHours;
  final double? workedHours;
  final double? scheduledHours;

  const OvertimeOnDutyPage({
    super.key,
    this.initialDate,
    this.initialTab = 0,
    this.eligibleHours,
    this.workedHours,
    this.scheduledHours,
  });

  @override
  State<OvertimeOnDutyPage> createState() => _OvertimeOnDutyPageState();
}

class _OvertimeOnDutyPageState extends State<OvertimeOnDutyPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late AttendanceRequestsCubit _cubit;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2, // Employee-side: Overtime (OT) & On-Duty (Approvals commented out)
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
              state.teamOvertimeRequests.length + state.teamOnDutyRequests.length;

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
                            _OvertimeTab(
                              state: state,
                              initialDate: widget.initialDate,
                              eligibleHours: widget.eligibleHours,
                              workedHours: widget.workedHours,
                              scheduledHours: widget.scheduledHours,
                            ),
                            _OnDutyTab(
                              state: state,
                              initialDate: widget.initialDate,
                            ),
                            // _OtOnDutyApprovalsTab(state: state), // Commented out for employee-side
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
                  AppLocalizations.of(context)!.att_req_ot_onduty_title,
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
                    AppLocalizations.of(context)!.att_req_tab_overtime,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Tab(
                  child: Text(
                    AppLocalizations.of(context)!.att_req_tab_onduty,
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
// TAB 1: EXTRA HOURS - OVERTIME (OT)
// =============================================================================

class _OvertimeTab extends StatefulWidget {
  final AttendanceRequestsState state;
  final DateTime? initialDate;
  final double? eligibleHours;
  final double? workedHours;
  final double? scheduledHours;

  const _OvertimeTab({
    required this.state,
    this.initialDate,
    this.eligibleHours,
    this.workedHours,
    this.scheduledHours,
  });

  @override
  State<_OvertimeTab> createState() => _OvertimeTabState();
}

class _OvertimeTabState extends State<_OvertimeTab> {
  late DateTime _selectedDate;
  final _reasonController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loadingDetails = false;
  AttendanceAnalyticsDay? _analyticsDay;
  String _employeeName = '';
  String _departmentName = '';

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _loadEmployeeAndDayDetails(_selectedDate);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadEmployeeAndDayDetails(DateTime date) async {
    if (mounted) setState(() => _loadingDetails = true);
    try {
      final prefs = SharedPref();
      final sobj = await prefs.getObject('session');
      final baseUrl = await prefs.getString('baseUrl');
      final empData = await prefs.getObject('employee_data');
      if (empData is Map) {
        final dept = empData['department_id'];
        _employeeName = empData['name']?.toString() ?? '';
        if (dept is List && dept.length > 1) {
          _departmentName = dept[1].toString();
        } else if (empData['department_name'] != null && empData['department_name'] != false) {
          _departmentName = empData['department_name'].toString();
        }
      }
      if (sobj == null || baseUrl == null || empData == null) {
        if (mounted) setState(() => _loadingDetails = false);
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
            _analyticsDay = list.isNotEmpty
                ? AttendanceAnalyticsDay.fromJson(list.first)
                : null;
            _loadingDetails = false;
          });
        }
      } finally {
        odoo.close();
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDetails = false);
    }
  }

  String _fmtHm(double hours) {
    final mins = (hours.abs() * 60).round();
    final h = mins ~/ 60;
    final m = mins % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  String _fmtLocalDateTime(String? utcStr) {
    if (utcStr == null || utcStr.isEmpty) return '--';
    try {
      final dt = DateTime.parse('${utcStr.replaceAll(' ', 'T')}Z').toLocal();
      return DateFormat('dd/MM/yyyy HH:mm:ss').format(dt);
    } catch (_) {
      return utcStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = ResponsiveUtil.horizontalPadding(context);
    final worked = _analyticsDay?.workedHours ?? widget.workedHours ?? 0.0;
    final hoursPerDay = _analyticsDay?.hoursPerDay ?? widget.scheduledHours ?? 8.0;
    final minOt = _analyticsDay?.applicableMinOtHours ?? 2.0;
    final allowedLimit = _analyticsDay?.allowedOtLimit ?? (hoursPerDay + minOt);
    final otHours = _analyticsDay != null
        ? _analyticsDay!.eligibleExtraHours
        : (widget.eligibleHours ?? 0.0);
    final isEligible = _analyticsDay?.canRequestOt ?? (otHours >= minOt && worked > 0);
    final selectedDateKey = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final existingOt = widget.state.myOvertimeRequests
        .where((r) => r.attendanceDate == selectedDateKey)
        .firstOrNull;
    final canSubmitOt = !_loadingDetails && existingOt == null && isEligible;

    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).languageCode;
    final cs = Theme.of(context).colorScheme;
    final progress = allowedLimit > 0 ? (worked / allowedLimit).clamp(0.0, 1.0) : 0.0;
    final remainingToLimit = (allowedLimit - worked).clamp(0.0, 24.0);

    return RefreshIndicator(
      onRefresh: () => context.read<AttendanceRequestsCubit>().fetchAllRequests(),
      child: ListView(
        padding: EdgeInsets.all(pad),
        children: [
          // Live Overtime Summary Card (matching Odoo Web fields + clear eligibility breakdown)
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: _cardDeco(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.indigo.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.more_time_rounded,
                        size: 20,
                        color: AppColors.indigo,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.att_req_ot_summary,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            DateFormat('EEE, dd MMM yyyy', localeTag).format(_selectedDate),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: cs.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: (isEligible ? AppColors.successGreen : AppColors.orange)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _loadingDetails
                              ? l10n.att_req_checking
                              : (isEligible ? l10n.att_req_ot_eligible : l10n.att_req_not_eligible),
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
                if (_loadingDetails) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: const LinearProgressIndicator(minHeight: 3),
                  ),
                ],
                if (_employeeName.isNotEmpty || _departmentName.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (_employeeName.isNotEmpty)
                        _InfoChip(
                          icon: Icons.person_outline_rounded,
                          label: _employeeName,
                        ),
                      if (_departmentName.isNotEmpty)
                        _InfoChip(
                          icon: Icons.apartment_rounded,
                          label: _departmentName,
                        ),
                      if (_analyticsDay?.shiftName != null &&
                          _analyticsDay!.shiftName!.isNotEmpty)
                        _InfoChip(
                          icon: Icons.schedule_rounded,
                          label: _analyticsDay!.shiftName!,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                // Progress vs Allowed OT Limit
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (isEligible ? AppColors.successGreen : AppColors.indigo)
                        .withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isEligible ? AppColors.successGreen : AppColors.indigo)
                          .withValues(alpha: 0.16),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.att_req_worked_hrs_label(_fmtHm(worked)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.att_req_ot_threshold_label(_fmtHm(allowedLimit)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: cs.onSurface.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: cs.onSurface.withValues(alpha: 0.1),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            isEligible ? AppColors.successGreen : AppColors.indigo,
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _loadingDetails
                            ? l10n.att_req_ot_calculating
                            : isEligible
                                ? l10n.att_req_ot_eligible_desc(
                                    _fmtHm(otHours),
                                    _fmtHm(hoursPerDay),
                                  )
                                : (worked <= 0
                                    ? l10n.att_req_ot_no_attendance
                                    : l10n.att_req_ot_need_more(
                                        _fmtHm(remainingToLimit),
                                        _fmtHm(minOt),
                                      )),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isEligible
                              ? AppColors.successGreen
                              : cs.onSurface.withValues(alpha: 0.68),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _OtMetricBox(
                        label: l10n.att_req_worked_hours,
                        value: '${_fmtHm(worked)} h',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _OtMetricBox(
                        label: l10n.att_req_shift_hours,
                        value: '${_fmtHm(hoursPerDay)} h',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _OtMetricBox(
                        label: l10n.att_req_min_ot_hours,
                        value: '${_fmtHm(minOt)} h',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _OtMetricBox(
                        label: l10n.att_req_eligible_ot,
                        value: '${_fmtHm(otHours)} h',
                        highlight: isEligible ? AppColors.successGreen : null,
                      ),
                    ),
                  ],
                ),
                if (_analyticsDay?.minCheckIn != null || _analyticsDay?.maxCheckOut != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _OtMetricBox(
                          label: l10n.att_req_check_in,
                          value: _fmtLocalDateTime(_analyticsDay?.minCheckIn),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _OtMetricBox(
                          label: l10n.att_req_check_out,
                          value: _fmtLocalDateTime(_analyticsDay?.maxCheckOut),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDeco(context),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.att_req_apply_ot_title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 90)),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                        _loadEmployeeAndDayDetails(picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.att_req_attendance_date,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              DateFormat('dd MMM yyyy', localeTag).format(_selectedDate),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.indigo),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (existingOt != null) ...[
                    _ValidationBanner(
                      text: l10n.att_req_ot_dup_msg(
                        selectedDateKey,
                        _localizedStatus(l10n, existingOt.state),
                      ),
                      color: AppColors.orange,
                    ),
                    const SizedBox(height: 12),
                  ] else if (!_loadingDetails && !isEligible) ...[
                    _ValidationBanner(
                      text: l10n.att_req_ot_not_eligible_msg(
                        _fmtHm(minOt),
                        _fmtHm(hoursPerDay),
                      ),
                      color: AppColors.dangerRed,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _reasonController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: l10n.att_req_ot_reason_hint,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? l10n.att_req_reason_required : null,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.indigo,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.grey.shade400,
                        disabledForegroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: canSubmitOt
                          ? () {
                              if (_formKey.currentState!.validate()) {
                                context.read<AttendanceRequestsCubit>().submitOvertime(
                                      attendanceDate: selectedDateKey,
                                      reason: _reasonController.text.trim(),
                                      overtimeHours: otHours > 0 ? otHours : widget.eligibleHours,
                                    );
                                _reasonController.clear();
                              }
                            }
                          : null,
                      child: Text(
                        existingOt != null
                            ? l10n.att_req_already_applied
                            : l10n.att_req_submit_ot,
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
          _SectionHeader(
            title: l10n.att_req_my_ot_requests,
            count: widget.state.myOvertimeRequests.length,
          ),
          const SizedBox(height: 12),
          if (widget.state.status == AttendanceRequestsStatus.loading &&
              widget.state.myOvertimeRequests.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (widget.state.myOvertimeRequests.isEmpty)
            _emptyMessage(context, l10n.att_req_no_ot_requests)
          else
            ...widget.state.myOvertimeRequests.map((req) => _OvertimeCard(request: req)),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: cs.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.indigo),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtMetricBox extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlight;
  const _OtMetricBox({required this.label, required this.value, this.highlight});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: (highlight ?? cs.onSurface).withValues(alpha: highlight != null ? 0.08 : 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (highlight ?? cs.onSurface).withValues(alpha: highlight != null ? 0.22 : 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: cs.onSurface.withValues(alpha: 0.58),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: highlight ?? cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  const _SectionHeader({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        if (count > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.indigo.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.indigo,
              ),
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// TAB 2: ON-DUTY (on.duty.form)
// =============================================================================

class _OnDutyTab extends StatefulWidget {
  final AttendanceRequestsState state;
  final DateTime? initialDate;
  const _OnDutyTab({required this.state, this.initialDate});

  @override
  State<_OnDutyTab> createState() => _OnDutyTabState();
}

class _OnDutyTabState extends State<_OnDutyTab> {
  late DateTime _startDate;
  late DateTime _endDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 18, minute: 0);
  final _reasonController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _startDate = widget.initialDate ?? DateTime.now();
    _endDate = widget.initialDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  String _toUtc(DateTime d, TimeOfDay t) {
    final dt = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    return dt.toUtc().toIso8601String().replaceAll('T', ' ').substring(0, 19);
  }

  OnDutyRequestModel? _findOverlappingOnDuty(DateTime startLocal, DateTime endLocal) {
    for (final req in widget.state.myOnDutyRequests) {
      if (req.state != 'submitted' && req.state != 'approved') continue;
      try {
        final s = DateTime.parse('${req.startDate.replaceAll(' ', 'T')}Z').toLocal();
        final e = DateTime.parse('${req.endDate.replaceAll(' ', 'T')}Z').toLocal();
        if (!endLocal.isBefore(s) && !startLocal.isAfter(e)) {
          return req;
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pad = ResponsiveUtil.horizontalPadding(context);
    final startLocal = DateTime(
      _startDate.year,
      _startDate.month,
      _startDate.day,
      _startTime.hour,
      _startTime.minute,
    );
    final endLocal = DateTime(
      _endDate.year,
      _endDate.month,
      _endDate.day,
      _endTime.hour,
      _endTime.minute,
    );
    final isInvalidRange = !endLocal.isAfter(startLocal);
    final overlapping = isInvalidRange ? null : _findOverlappingOnDuty(startLocal, endLocal);
    final canSubmitOd = !isInvalidRange && overlapping == null;
    return RefreshIndicator(
      onRefresh: () => context.read<AttendanceRequestsCubit>().fetchAllRequests(),
      child: ListView(
        padding: EdgeInsets.all(pad),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDeco(context),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.att_req_apply_onduty_title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _dateTile(context, l10n.att_req_start_date, _startDate, (d) {
                          setState(() {
                            _startDate = d;
                            if (_endDate.isBefore(d)) _endDate = d;
                          });
                        }),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _dateTile(context, l10n.att_req_end_date, _endDate, (d) {
                          setState(() => _endDate = d);
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _timeTile(context, l10n.att_req_start_time, _startTime, (t) => setState(() => _startTime = t)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _timeTile(context, l10n.att_req_end_time, _endTime, (t) => setState(() => _endTime = t)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (isInvalidRange) ...[
                    _ValidationBanner(
                      text: l10n.att_req_onduty_invalid_range,
                      color: AppColors.dangerRed,
                    ),
                    const SizedBox(height: 12),
                  ] else if (overlapping != null) ...[
                    _ValidationBanner(
                      text: l10n.att_req_onduty_overlap_msg(
                        overlapping.uniqueId,
                        _localizedStatus(l10n, overlapping.state),
                      ),
                      color: AppColors.orange,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _reasonController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: l10n.att_req_onduty_reason_hint,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? l10n.att_req_reason_required : null,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.indigo,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.grey.shade400,
                        disabledForegroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: canSubmitOd
                          ? () {
                              if (_formKey.currentState!.validate()) {
                                context.read<AttendanceRequestsCubit>().submitOnDuty(
                                      startDateUtc: _toUtc(_startDate, _startTime),
                                      endDateUtc: _toUtc(_endDate, _endTime),
                                      reason: _reasonController.text.trim(),
                                    );
                                _reasonController.clear();
                              }
                            }
                          : null,
                      child: Text(
                        overlapping != null
                            ? l10n.att_req_already_applied
                            : l10n.att_req_submit_onduty,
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
          _SectionHeader(
            title: l10n.att_req_my_onduty_requests,
            count: widget.state.myOnDutyRequests.length,
          ),
          const SizedBox(height: 12),
          if (widget.state.status == AttendanceRequestsStatus.loading &&
              widget.state.myOnDutyRequests.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (widget.state.myOnDutyRequests.isEmpty)
            _emptyMessage(context, l10n.att_req_no_onduty_requests)
          else
            ...widget.state.myOnDutyRequests.map((req) => _OnDutyCard(request: req)),
        ],
      ),
    );
  }

  Widget _dateTile(BuildContext context, String label, DateTime d, ValueChanged<DateTime> onPick) {
    final localeTag = Localizations.localeOf(context).languageCode;
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: d,
          firstDate: DateTime.now().subtract(const Duration(days: 60)),
          lastDate: DateTime.now().add(const Duration(days: 90)),
        );
        if (picked != null) onPick(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                DateFormat('dd MMM yyyy', localeTag).format(d),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.calendar_today_rounded, size: 15, color: AppColors.indigo),
          ],
        ),
      ),
    );
  }

  Widget _timeTile(BuildContext context, String label, TimeOfDay t, ValueChanged<TimeOfDay> onPick) {
    return InkWell(
      onTap: () async {
        final picked = await showTimePicker(context: context, initialTime: t);
        if (picked != null) onPick(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                t.format(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.access_time_rounded, size: 15, color: AppColors.indigo),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// TAB 3: TEAM APPROVALS (OT + ON-DUTY)
// =============================================================================

class _OtOnDutyApprovalsTab extends StatelessWidget {
  final AttendanceRequestsState state;
  const _OtOnDutyApprovalsTab({required this.state});

  Future<void> _reject(BuildContext context, String wizardField, int id) async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Request'),
        content: TextField(
          controller: ctrl,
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
              if (ctrl.text.trim().isNotEmpty) Navigator.pop(ctx, ctrl.text.trim());
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (reason != null && context.mounted) {
      context.read<AttendanceRequestsCubit>().rejectRequest(
            wizardField: wizardField,
            requestId: id,
            rejectionReason: reason,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = ResponsiveUtil.horizontalPadding(context);
    final hasAny = state.teamOvertimeRequests.isNotEmpty ||
        state.teamOnDutyRequests.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () => context.read<AttendanceRequestsCubit>().fetchAllRequests(),
      child: ListView(
        padding: EdgeInsets.all(pad),
        children: [
          if (!hasAny)
            _emptyMessage(context, 'No pending Overtime or On-Duty approvals.')
          else ...[
            if (state.teamOvertimeRequests.isNotEmpty) ...[
              const Text('Pending Overtime Requests', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              ...state.teamOvertimeRequests.map(
                (req) => _OvertimeCard(
                  request: req,
                  showActions: true,
                  onApprove: () => context
                      .read<AttendanceRequestsCubit>()
                      .approveRequest('attendance.grace.overtime.request', req.id),
                  onReject: () => _reject(context, 'overtime_request_id', req.id),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (state.teamOnDutyRequests.isNotEmpty) ...[
              const Text('Pending On-Duty Requests', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              ...state.teamOnDutyRequests.map(
                (req) => _OnDutyCard(
                  request: req,
                  showActions: true,
                  onApprove: () => context
                      .read<AttendanceRequestsCubit>()
                      .approveRequest('on.duty.form', req.id),
                  onReject: () => _reject(context, 'on_duty_request_id', req.id),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _OvertimeCard extends StatelessWidget {
  final OvertimeRequestModel request;
  final bool showActions;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  const _OvertimeCard({
    required this.request,
    this.showActions = false,
    this.onApprove,
    this.onReject,
  });

  String _fmtHm(double hours) {
    final mins = (hours.abs() * 60).round();
    final h = mins ~/ 60;
    final m = mins % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  String _fmtPrettyDate(String dateStr, String localeTag) {
    try {
      final dt = DateTime.parse(dateStr);
      return DateFormat('EEE, dd MMM yyyy', localeTag).format(dt);
    } catch (_) {
      return dateStr;
    }
  }

  String _fmtPunchTime(String? utcStr, String localeTag) {
    if (utcStr == null || utcStr.isEmpty) return '--';
    try {
      final dt = DateTime.parse('${utcStr.replaceAll(' ', 'T')}Z').toLocal();
      return DateFormat('hh:mm a', localeTag).format(dt);
    } catch (_) {
      return utcStr;
    }
  }

  Color _accentForState(String state) {
    switch (state) {
      case 'approved':
        return AppColors.successGreen;
      case 'rejected':
        return AppColors.dangerRed;
      case 'submitted':
        return AppColors.orange;
      default:
        return AppColors.indigo;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).languageCode;
    final cs = Theme.of(context).colorScheme;
    final accent = _accentForState(request.state);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: _cardDeco(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.more_time_rounded, size: 19, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      showActions
                          ? '${request.employeeId?.name ?? 'Employee'} • ${_fmtPrettyDate(request.attendanceDate, localeTag)}'
                          : _fmtPrettyDate(request.attendanceDate, localeTag),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.att_req_shift_min_ot(
                        _fmtHm(request.hoursPerDay),
                        _fmtHm(request.applicableMinimumOtHours),
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              _StatusTag(state: request.state),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _OtMetricBox(
                  label: l10n.att_req_ot_hours,
                  value: '${_fmtHm(request.overtimeHours)} h',
                  highlight: AppColors.indigo,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _OtMetricBox(
                  label: l10n.att_req_worked,
                  value: '${_fmtHm(request.workedHours)} h',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _OtMetricBox(
                  label: l10n.att_req_ot_limit,
                  value: '${_fmtHm(request.allowedOtLimit)} h',
                ),
              ),
            ],
          ),
          if (request.checkIn != null || request.checkOut != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.login_rounded, size: 14, color: AppColors.successGreen),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      l10n.att_req_in_prefix(_fmtPunchTime(request.checkIn, localeTag)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(Icons.logout_rounded, size: 14, color: AppColors.orange),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      l10n.att_req_out_prefix(_fmtPunchTime(request.checkOut, localeTag)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (request.reason.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: 0.035),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notes_rounded,
                    size: 14,
                    color: cs.onSurface.withValues(alpha: 0.55),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      request.reason,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (request.responsibleApproverId != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 13,
                  color: cs.onSurface.withValues(alpha: 0.55),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    l10n.att_req_approver_prefix(request.responsibleApproverId!.name),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (request.rejectionReason != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.dangerRed.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                l10n.att_req_rejected_prefix(request.rejectionReason!),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.dangerRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (showActions) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.dangerRed,
                      side: const BorderSide(color: AppColors.dangerRed),
                    ),
                    onPressed: onReject,
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.successGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onApprove,
                    child: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OnDutyCard extends StatelessWidget {
  final OnDutyRequestModel request;
  final bool showActions;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  const _OnDutyCard({
    required this.request,
    this.showActions = false,
    this.onApprove,
    this.onReject,
  });

  String _fmtDateTime(String utcStr, String localeTag) {
    if (utcStr.isEmpty) return '--';
    try {
      final dt = DateTime.parse('${utcStr.replaceAll(' ', 'T')}Z').toLocal();
      return DateFormat('dd MMM, hh:mm a', localeTag).format(dt);
    } catch (_) {
      return utcStr;
    }
  }

  Color _accentForState(String state) {
    switch (state) {
      case 'approved':
        return AppColors.successGreen;
      case 'rejected':
        return AppColors.dangerRed;
      case 'submitted':
        return AppColors.orange;
      default:
        return AppColors.indigo;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeTag = Localizations.localeOf(context).languageCode;
    final cs = Theme.of(context).colorScheme;
    final accent = _accentForState(request.state);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: _cardDeco(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.work_history_rounded, size: 19, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  showActions
                      ? '${request.employeeId?.name ?? 'Employee'} • ${request.uniqueId}'
                      : l10n.att_req_onduty_label(request.uniqueId),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              _StatusTag(state: request.state),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cs.onSurface.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_available_rounded, size: 15, color: AppColors.indigo),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${_fmtDateTime(request.startDate, localeTag)}  →  ${_fmtDateTime(request.endDate, localeTag)}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          if (request.reason.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: 0.035),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notes_rounded,
                    size: 14,
                    color: cs.onSurface.withValues(alpha: 0.55),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      request.reason,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (request.rejectionReason != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.dangerRed.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                l10n.att_req_rejected_prefix(request.rejectionReason!),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.dangerRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (showActions) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.dangerRed,
                      side: const BorderSide(color: AppColors.dangerRed),
                    ),
                    onPressed: onReject,
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.successGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onApprove,
                    child: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  final String state;
  const _StatusTag({required this.state});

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
        _localizedStatus(l10n, state),
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}

String _localizedStatus(AppLocalizations l10n, String state) {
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

BoxDecoration _cardDeco(BuildContext context) {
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

Widget _emptyMessage(BuildContext context, String text) {
  return Container(
    padding: const EdgeInsets.all(24),
    alignment: Alignment.center,
    decoration: _cardDeco(context),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
    ),
  );
}

class _ValidationBanner extends StatelessWidget {
  final String text;
  final Color color;
  const _ValidationBanner({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
