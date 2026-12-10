import 'package:shimmer/shimmer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_app/features/leave/cubit/leave_cubit.dart';
import 'package:flutter_app/features/leave/cubit/leave_state.dart';
import 'package:flutter_app/features/leave/models/leave_model.dart';
import 'package:flutter_app/features/leave/models/leave_type_model.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/routes.dart';
import 'package:intl/intl.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';
import 'package:flutter_app/core/widget/loading_overlay.dart';

class LeaveListScreen extends StatefulWidget {
  const LeaveListScreen({super.key});

  @override
  State<LeaveListScreen> createState() => _LeaveListScreenState();
}

class _LeaveListScreenState extends State<LeaveListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<LeaveCubit>().fetchLeavesAndTypes();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BlocListener<LeaveCubit, LeaveState>(
      listenWhen: (previous, current) => previous.status != current.status || previous.errorMessage != current.errorMessage || previous.successMessage != current.successMessage,
      listener: (context, state) {
          if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;

        if (state.status == LeaveStatus.submitted && state.successMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.successMessage!), backgroundColor: Colors.green),
          );
          context.read<LeaveCubit>().clearMessages();
        } else if (state.status == LeaveStatus.failure && state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.errorMessage!), backgroundColor: Colors.red),
          );
          context.read<LeaveCubit>().clearMessages();
        }
      },
      child: BlocBuilder<LeaveCubit, LeaveState>(
        builder: (context, state) {
          return LoadingOverlay(
            isLoading: state.status == LeaveStatus.submitting,
            child: Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              body: Column(
                children: [
                  _buildHeader(context, l10n),
                  Expanded(
                    child: SafeArea(
                      top: false,
                      left: false,
                      right: false,
                      child: RefreshIndicator(
                        onRefresh: () => context.read<LeaveCubit>().fetchLeavesAndTypes(),
                        color: AppColors.indigo,
                        child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          if (state.status == LeaveStatus.loading && state.leaves.isEmpty)
                            SliverFillRemaining(
                              child: Shimmer.fromColors(
                                baseColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey[800]! : Colors.grey[300]!,
                                highlightColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey[700]! : Colors.grey[100]!,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        height: 20,
                                        width: 140,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      GridView.builder(
                                        padding: EdgeInsets.zero,
                                        shrinkWrap: true,
                                        physics: const NeverScrollableScrollPhysics(),
                                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 2,
                                          crossAxisSpacing: 12,
                                          mainAxisSpacing: 12,
                                          childAspectRatio: 1.2,
                                        ),
                                        itemCount: 4,
                                        itemBuilder: (context, index) => Container(
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(24),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 32),
                                      Container(
                                        height: 20,
                                        width: 120,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Expanded(
                                        child: ListView.builder(
                                          itemCount: 2,
                                          padding: EdgeInsets.zero,
                                          physics: const NeverScrollableScrollPhysics(),
                                          itemBuilder: (context, index) => Container(
                                            height: 100,
                                            margin: const EdgeInsets.only(bottom: 16),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius: BorderRadius.circular(24),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else if (state.status == LeaveStatus.failure && state.leaves.isEmpty)
                            SliverFillRemaining(
                              child: Center(child: Text("Error: ${state.errorMessage}", style: const TextStyle(color: Colors.red))),
                            )
                          else ...[
                            if (state.leaveTypes.isNotEmpty)
                              SliverToBoxAdapter(
                                child: _BalanceSummary(leaveTypes: state.leaveTypes, l10n: l10n),
                              ),
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  ResponsiveUtil.horizontalPadding(context),
                                  24,
                                  ResponsiveUtil.horizontalPadding(context),
                                  12,
                                ),
                                child: Builder(
                                  builder: (context) {
                                    final count = state.leaves
                                        .where((l) => l.state != 'cancel' && l.state != 'refuse')
                                        .length;
                                    return Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'My Requests',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(context).colorScheme.onSurface,
                                          ),
                                        ),
                                        if (count > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppColors.indigo.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              '$count Active',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.indigo,
                                              ),
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                ResponsiveUtil.horizontalPadding(context),
                                0,
                                ResponsiveUtil.horizontalPadding(context),
                                96,
                              ),
                              sliver: Builder(
                                builder: (context) {
                                  final activeLeaves = state.leaves.where((l) => l.state != 'cancel' && l.state != 'refuse').toList();
                                  if (activeLeaves.isEmpty) {
                                    return SliverFillRemaining(hasScrollBody: false, child: _buildEmptyState(context, l10n));
                                  }
                                  return SliverList(
                                    delegate: SliverChildBuilderDelegate(
                                      (context, index) => _LeaveCard(leave: activeLeaves[index]),
                                      childCount: activeLeaves.length,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ),
                  ),
                ],
              ),
              floatingActionButton: _buildFAB(context, l10n, state),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppLocalizations l10n) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1E1B4B), AppColors.indigo, AppColors.brightBlue],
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
            8,
            ResponsiveUtil.horizontalPadding(context),
            18,
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
              ),
              Expanded(
                child: Text(
                  l10n.my_time_off,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 22),
                onPressed: () => context.read<LeaveCubit>().fetchLeavesAndTypes(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFAB(BuildContext context, AppLocalizations l10n, LeaveState state) {
    double totalRemaining = 0.0;
    for (var t in state.leaveTypes) {
      totalRemaining += t.remainingLeaves;
    }
    final bool hasUnpaid = state.leaveTypes.any((t) => t.name.toLowerCase().contains('unpaid'));
    final bool hasNoLeaves = state.status == LeaveStatus.success && totalRemaining <= 0.0 && !hasUnpaid;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (hasNoLeaves ? Colors.grey : AppColors.indigo).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: FloatingActionButton.extended(
        onPressed: () async {
          if (hasNoLeaves) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("You don't have any leaves available."),
                backgroundColor: Colors.redAccent,
                duration: Duration(seconds: 3),
              ),
            );
            return;
          }
          final result = await Navigator.pushNamed(context, Routes.applyLeave);
          if (result == true && mounted) {
            context.read<LeaveCubit>().fetchLeavesAndTypes();
          }
        },
        backgroundColor: hasNoLeaves ? Colors.grey.shade400 : AppColors.indigo,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(l10n.request_leave, 
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 0.5)
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, AppLocalizations l10n) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 60),
        Container(
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: Theme.of(context).shadowColor.withOpacity(0.05), blurRadius: 20),
            ],
          ),
          child: Icon(Icons.event_note_rounded, size: 80, color: AppColors.indigo.withOpacity(0.1)),
        ),
        const SizedBox(height: 24),
        Text(l10n.no_leave_records, 
          style: TextStyle(fontSize: 20, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)
        ),
        const SizedBox(height: 12),
        Text(l10n.leave_history_info, 
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), height: 1.5)
        ),
      ],
    );
  }
}

class _BalanceSummary extends StatelessWidget {
  final List<LeaveType> leaveTypes;
  final AppLocalizations l10n;
  const _BalanceSummary({required this.leaveTypes, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final isCompact = ResponsiveUtil.isCompact(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            ResponsiveUtil.horizontalPadding(context),
            20,
            ResponsiveUtil.horizontalPadding(context),
            12,
          ),
          child: Text(l10n.leave_balance,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface)
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: ResponsiveUtil.horizontalPadding(context)),
          child: GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: ResponsiveUtil.getCrossAxisCount(context, compact: 2, mobile: 2, tablet: 4),
              crossAxisSpacing: isCompact ? 8 : 12,
              mainAxisSpacing: isCompact ? 8 : 12,
              mainAxisExtent: (isCompact ? 114.0 : 120.0) *
                  MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35),
            ),
            itemCount: leaveTypes.length,
            itemBuilder: (context, index) {
              final type = leaveTypes[index];
              return _BalanceCard(type: type, l10n: l10n);
            },
          ),
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final LeaveType type;
  final AppLocalizations l10n;
  const _BalanceCard({required this.type, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final color = Colors.primaries[(type.name.hashCode).abs() % Colors.primaries.length];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxL = type.maxLeaves > 0 ? type.maxLeaves : 0.0;
    final ratio = maxL > 0 ? (type.remainingLeaves / maxL).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.28 : 0.18),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  type.name,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.75),
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.event_available_rounded, size: 13, color: color),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                type.remainingLeaves.toStringAsFixed(1),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 3, left: 4),
                child: Text(
                  "/ ${type.maxLeaves.toInt()}",
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 4,
                  backgroundColor: color.withValues(alpha: 0.12),
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.days_available,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LeaveCard extends StatelessWidget {
  final LeaveRequest leave;
  const _LeaveCard({required this.leave});

  Color _getStatusColor() {
    switch (leave.state) {
      case 'validate': return AppColors.successGreen;
      case 'confirm': return Colors.blue;
      case 'refuse': return AppColors.dangerRed;
      case 'cancel': return Colors.grey;
      default: return Colors.orange;
    }
  }

  String _getStatusText(AppLocalizations l10n) {
    switch (leave.state) {
      case 'validate': return l10n.approved;
      case 'confirm': return 'To Approve';
      case 'refuse': return l10n.refused;
      case 'cancel': return l10n.cancelled;
      case 'draft': return l10n.draft;
      default: return leave.state;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final statusColor = _getStatusColor();
    final typeColor = Colors.primaries[(leave.holidayStatusId?.name.hashCode ?? 0).abs() % Colors.primaries.length];

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: typeColor.withValues(alpha: isDark ? 0.28 : 0.18),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: typeColor.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: typeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.event_note_rounded, size: 18, color: typeColor),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          leave.holidayStatusId?.name ?? "Leave Request",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                      _StatusBadge(text: _getStatusText(l10n), color: statusColor),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            leave.requestDateFrom != null && leave.requestDateTo != null
                                ? "${DateFormat('dd MMM').format(leave.requestDateFrom!)} - ${DateFormat('dd MMM yyyy').format(leave.requestDateTo!)}"
                                : "",
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (leave.durationDisplay != null && leave.durationDisplay!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.indigo.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              leave.durationDisplay!,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.indigo,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (leave.requestUnitHalf || leave.workingScheduleName != null) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (leave.requestUnitHalf)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.brightBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              leave.halfDayTimeDisplay ??
                                  (leave.requestDateFromPeriod == 'pm' ? 'Second Half (PM)' : 'First Half (AM)'),
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.brightBlue),
                            ),
                          ),
                        if (leave.workingScheduleName != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.indigo.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              leave.workingScheduleName!,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.indigo),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (leave.name != null && leave.name!.isNotEmpty) ...[
                    const Divider(height: 32),
                    Text(leave.name!, 
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 12, height: 1.4),
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (leave.state == 'draft' || leave.state == 'confirm' || leave.state == 'validate')
              _buildActions(context, l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildActions(BuildContext context, AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: 0.3))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (leave.state == 'draft') ...[
            TextButton.icon(
              onPressed: () => _showDeleteDialog(context, l10n),
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
              label: Text(l10n.delete_draft, style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: () => context.read<LeaveCubit>().submitLeave(leave.id),
              icon: const Icon(Icons.send_rounded, size: 18, color: Colors.green),
              label: Text(l10n.submit, style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ] else
            TextButton.icon(
              onPressed: () => _showCancelDialog(context, l10n),
              icon: const Icon(Icons.cancel_outlined, size: 18, color: Colors.orangeAccent),
              label: Text(l10n.cancel_leave, style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  void _showCancelDialog(BuildContext context, AppLocalizations l10n) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(l10n.cancel_request_q, style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
      content: Text(l10n.cancel_request_confirm, style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.no)),
        TextButton(onPressed: () { Navigator.pop(ctx); context.read<LeaveCubit>().cancelLeave(leave.id); },
          child: Text(l10n.yes_cancel, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        ),
      ],
    ));
  }

  void _showDeleteDialog(BuildContext context, AppLocalizations l10n) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(l10n.delete_draft_q, style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
      content: Text(l10n.delete_draft_confirm, style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
        TextButton(onPressed: () { Navigator.pop(ctx); context.read<LeaveCubit>().deleteLeave(leave.id); },
          child: Text(l10n.delete, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        ),
      ],
    ));
  }
}

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;
  const _StatusBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}
