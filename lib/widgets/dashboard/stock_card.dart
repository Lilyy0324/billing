import 'package:flutter/material.dart';

import '../../models/mobile.dart';
import '../mobile/mobile_status_badge.dart';
import '../common/empty_state.dart';

/// Stock broken down by status.
///
/// Counts only — no valuation, no cost. This appears on the staff
/// dashboard, where "how many phones do we have" is operational
/// information and "what are they worth" is not.
class StockSummaryCard extends StatelessWidget {
  final Map<MobileStatus, int> countsByStatus;
  final void Function(MobileStatus status)? onStatusTap;

  const StockSummaryCard({
    super.key,
    required this.countsByStatus,
    this.onStatusTap,
  });

  int get _total =>
      countsByStatus.values.fold(0, (sum, count) => sum + count);

  /// Handsets physically present, i.e. everything except sold.
  int get _onHand => countsByStatus.entries
      .where((e) => e.key.isOnHand)
      .fold(0, (sum, e) => sum + e.value);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_total == 0) {
      return const SectionCard(
        title: 'Stock Status',
        icon: Icons.inventory_2_outlined,
        child: EmptyState(
          icon: Icons.smartphone_outlined,
          title: 'No stock yet',
          message: 'Add your first mobile to see it here.',
          compact: true,
        ),
      );
    }

    return SectionCard(
      title: 'Stock Status',
      subtitle: '$_onHand handset${_onHand == 1 ? '' : 's'} on hand',
      icon: Icons.inventory_2_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A single proportional bar reads faster than five numbers.
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  for (final status in MobileStatus.values)
                    if ((countsByStatus[status] ?? 0) > 0)
                      Expanded(
                        flex: countsByStatus[status]!,
                        child: Container(color: status.color),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final status in MobileStatus.values)
            _StatusRow(
              status: status,
              count: countsByStatus[status] ?? 0,
              total: _total,
              onTap: onStatusTap == null
                  ? null
                  : () => onStatusTap!(status),
            ),
          const SizedBox(height: 4),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Total records',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: .6),
                ),
              ),
              const Spacer(),
              Text(
                '$_total',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final MobileStatus status;
  final int count;
  final int total;
  final VoidCallback? onTap;

  const _StatusRow({
    required this.status,
    required this.count,
    required this.total,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final share = total == 0 ? 0.0 : count / total;

    return InkWell(
      onTap: count == 0 ? null : onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: count == 0
                    ? status.color.withValues(alpha: .25)
                    : status.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                status.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface
                      .withValues(alpha: count == 0 ? .4 : .75),
                ),
              ),
            ),
            Text(
              '${(share * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                fontSize: 11,
                color:
                    theme.colorScheme.onSurface.withValues(alpha: .42),
              ),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 34,
              child: Text(
                '$count',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: count == 0
                      ? theme.colorScheme.onSurface.withValues(alpha: .35)
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
