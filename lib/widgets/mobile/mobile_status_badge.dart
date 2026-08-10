import 'package:flutter/material.dart';

import '../../models/mobile.dart';
import '../../theme/app_colors.dart';

/// Colour and icon for each status, in one place so a status looks
/// identical in the table, on the details screen and on the dashboard.
extension MobileStatusStyle on MobileStatus {
  Color get color => switch (this) {
        MobileStatus.inStock => AppColors.statusInStock,
        MobileStatus.reserved => AppColors.statusReserved,
        MobileStatus.sold => AppColors.statusSold,
        MobileStatus.returned => AppColors.statusReturned,
        MobileStatus.service => AppColors.statusService,
      };

  IconData get icon => switch (this) {
        MobileStatus.inStock => Icons.inventory_2_outlined,
        MobileStatus.reserved => Icons.bookmark_outline,
        MobileStatus.sold => Icons.check_circle_outline,
        MobileStatus.returned => Icons.undo_rounded,
        MobileStatus.service => Icons.build_outlined,
      };
}

/// A pill showing a handset's status.
class MobileStatusBadge extends StatelessWidget {
  final MobileStatus status;
  final bool compact;
  final bool showIcon;

  const MobileStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
    this.showIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = status.color;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4.5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: .32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[
            Icon(status.icon, size: compact ? 11 : 12.5, color: color),
            SizedBox(width: compact ? 4 : 5),
          ],
          Text(
            status.label,
            style: TextStyle(
              fontSize: compact ? 9.5 : 10.5,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// A small count-per-status chip, for the stock filter bar.
class StatusFilterChip extends StatelessWidget {
  final MobileStatus? status;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;
  final String? allLabel;

  const StatusFilterChip({
    super.key,
    required this.status,
    required this.count,
    required this.isSelected,
    required this.onTap,
    this.allLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = status?.color ?? theme.colorScheme.primary;
    final label = status?.label ?? (allLabel ?? 'ALL');

    return Material(
      color: isSelected ? color.withValues(alpha: .12) : Colors.transparent,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: isSelected
                  ? color.withValues(alpha: .45)
                  : theme.colorScheme.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: isSelected
                      ? color
                      : theme.colorScheme.onSurface.withValues(alpha: .65),
                ),
              ),
              const SizedBox(width: 7),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isSelected
                      ? color.withValues(alpha: .18)
                      : theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? color
                        : theme.colorScheme.onSurface.withValues(alpha: .6),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
