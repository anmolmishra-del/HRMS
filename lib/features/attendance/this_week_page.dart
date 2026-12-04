import 'package:flutter/material.dart';

/// Displays a responsive weekly attendance summary card.
class WeekSummaryCard extends StatelessWidget {
  final int presentDays;
  final int absentDays;
  final int leaveDays;

  const WeekSummaryCard({
    super.key,
    this.presentDays = 0,
    this.absentDays = 0,
    this.leaveDays = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This Week',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _summaryTile(context, label: 'Present', value: '$presentDays Days'),
              _summaryTile(context, label: 'Absent', value: '$absentDays Day${absentDays == 1 ? '' : 's'}'),
              _summaryTile(context, label: 'Leave', value: '$leaveDays'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryTile(BuildContext context, {required String label, required String value}) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
      ],
    );
  }
}
