import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';
import 'package:flutter_app/core/widget/loading_overlay.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_requests_cubit.dart';
import 'package:flutter_app/features/attendance/cubit/attendance_requests_state.dart';
import 'package:flutter_app/features/attendance/models/attendance_request_models.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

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
      padding: EdgeInsets.fromLTRB(
        ResponsiveUtil.horizontalPadding(context),
        52,
        ResponsiveUtil.horizontalPadding(context),
        16,
      ),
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
                  'Overtime & On-Duty',
                  textAlign: TextAlign.center,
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
              tabs: const [
                Tab(text: 'Overtime (OT)'),
                Tab(text: 'On-Duty'),
                // Tab(
                //   text: pendingCount > 0 ? 'Approvals ($pendingCount)' : 'Approvals',
                // ),
              ],
            ),
          ),
        ],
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

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pad = ResponsiveUtil.horizontalPadding(context);
    return RefreshIndicator(
      onRefresh: () => context.read<AttendanceRequestsCubit>().fetchAllRequests(),
      child: ListView(
        padding: EdgeInsets.all(pad),
        children: [
          if (widget.eligibleHours != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppColors.successGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.timer_outlined, color: AppColors.successGreen),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Eligible Extra Hours: ${widget.eligibleHours!.toStringAsFixed(2)} hrs',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.successGreen,
                          ),
                        ),
                        if (widget.workedHours != null && widget.scheduledHours != null)
                          Text(
                            'Worked ${widget.workedHours!.toStringAsFixed(2)}h vs Shift ${widget.scheduledHours!.toStringAsFixed(2)}h',
                            style: const TextStyle(fontSize: 11),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDeco(context),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Apply for Overtime (Extra Hours)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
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
                      if (picked != null) setState(() => _selectedDate = picked);
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Attendance Date',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(DateFormat('dd MMM yyyy').format(_selectedDate)),
                          const Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.indigo),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _reasonController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Overtime work details / reason',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Reason is required' : null,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.indigo,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          context.read<AttendanceRequestsCubit>().submitOvertime(
                                attendanceDate: DateFormat('yyyy-MM-dd').format(_selectedDate),
                                reason: _reasonController.text.trim(),
                                overtimeHours: widget.eligibleHours,
                              );
                          _reasonController.clear();
                        }
                      },
                      child: const Text('Submit Overtime Request', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'My Overtime Requests',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (widget.state.myOvertimeRequests.isEmpty)
            _emptyMessage(context, 'No overtime requests submitted yet.')
          else
            ...widget.state.myOvertimeRequests.map((req) => _OvertimeCard(request: req)),
        ],
      ),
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

  @override
  Widget build(BuildContext context) {
    final pad = ResponsiveUtil.horizontalPadding(context);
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
                  const Text(
                    'Apply for On-Duty',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _dateTile(context, 'Start Date', _startDate, (d) {
                          setState(() {
                            _startDate = d;
                            if (_endDate.isBefore(d)) _endDate = d;
                          });
                        }),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _dateTile(context, 'End Date', _endDate, (d) {
                          setState(() => _endDate = d);
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _timeTile(context, 'Start Time', _startTime, (t) => setState(() => _startTime = t)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _timeTile(context, 'End Time', _endTime, (t) => setState(() => _endTime = t)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _reasonController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'On-Duty location / purpose',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Reason is required' : null,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.indigo,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          context.read<AttendanceRequestsCubit>().submitOnDuty(
                                startDateUtc: _toUtc(_startDate, _startTime),
                                endDateUtc: _toUtc(_endDate, _endTime),
                                reason: _reasonController.text.trim(),
                              );
                          _reasonController.clear();
                        }
                      },
                      child: const Text('Submit On-Duty Request', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'My On-Duty Requests',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (widget.state.myOnDutyRequests.isEmpty)
            _emptyMessage(context, 'No On-Duty requests submitted yet.')
          else
            ...widget.state.myOnDutyRequests.map((req) => _OnDutyCard(request: req)),
        ],
      ),
    );
  }

  Widget _dateTile(BuildContext context, String label, DateTime d, ValueChanged<DateTime> onPick) {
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
        ),
        child: Text(DateFormat('dd MMM yyyy').format(d)),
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
        ),
        child: Text(t.format(context)),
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

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(context),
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
              _StatusTag(state: request.state),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Extra Hours: ${request.overtimeHours.toStringAsFixed(2)}h • Worked: ${request.workedHours.toStringAsFixed(2)}h (Shift: ${request.hoursPerDay.toStringAsFixed(1)}h)',
            style: const TextStyle(fontSize: 12, color: AppColors.indigo, fontWeight: FontWeight.w600),
          ),
          if (request.reason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(request.reason, style: const TextStyle(fontSize: 12)),
          ],
          if (request.responsibleApproverId != null) ...[
            const SizedBox(height: 4),
            Text(
              'Approver: ${request.responsibleApproverId!.name}',
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
            ),
          ],
          if (request.rejectionReason != null) ...[
            const SizedBox(height: 4),
            Text('Rejected: ${request.rejectionReason}', style: const TextStyle(fontSize: 11, color: AppColors.dangerRed)),
          ],
          if (showActions) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerRed, side: const BorderSide(color: AppColors.dangerRed)),
                    onPressed: onReject,
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen, foregroundColor: Colors.white),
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

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  showActions
                      ? '${request.employeeId?.name ?? 'Employee'} • ${request.uniqueId}'
                      : 'On-Duty ${request.uniqueId}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              _StatusTag(state: request.state),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${request.startDate} → ${request.endDate}',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
          ),
          if (request.reason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(request.reason, style: const TextStyle(fontSize: 12)),
          ],
          if (request.rejectionReason != null) ...[
            const SizedBox(height: 4),
            Text('Rejected: ${request.rejectionReason}', style: const TextStyle(fontSize: 11, color: AppColors.dangerRed)),
          ],
          if (showActions) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerRed, side: const BorderSide(color: AppColors.dangerRed)),
                    onPressed: onReject,
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen, foregroundColor: Colors.white),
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
    Color color;
    String label;
    switch (state) {
      case 'approved':
        color = AppColors.successGreen;
        label = 'Approved';
        break;
      case 'rejected':
        color = AppColors.dangerRed;
        label = 'Rejected';
        break;
      case 'submitted':
        color = AppColors.orange;
        label = 'Pending';
        break;
      case 'canceled':
        color = Colors.grey;
        label = 'Canceled';
        break;
      default:
        color = Colors.grey;
        label = state.toUpperCase();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
    );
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
