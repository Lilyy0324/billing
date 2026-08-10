import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// A headline metric tile.
///
/// The building block of both dashboards. Deliberately generic: the
/// difference between a staff tile and an admin tile is *what is passed
/// in*, not a different widget — the gate lives in the providers, so
/// there is no chance of a "profit variant" leaking onto a staff screen.
class DashboardCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  /// Small caption under the value, e.g. "3 added today".
  final String? subtitle;

  /// Period-on-period change, as a percentage. Rendered green when
  /// positive, red when negative.
  final double? trend;
  final String? trendLabel;

  final VoidCallback? onTap;
  final bool isLoading;

  const DashboardCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color = AppColors.primary,
    this.subtitle,
    this.trend,
    this.trendLabel,
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .11),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 18, color: color),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      label.toUpperCase(),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .55),
                      ),
                    ),
                  ),
                  if (onTap != null)
                    Icon(
                      Icons.arrow_forward,
                      size: 14,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .3),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (isLoading)
                Container(
                  height: 30,
                  width: 110,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                )
              else
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
              if (subtitle != null || trend != null) ...[
                const SizedBox(height: 7),
                Row(
                  children: [
                    if (trend != null) ...[
                      _TrendChip(trend: trend!),
                      const SizedBox(width: 7),
                    ],
                    if (subtitle != null || trendLabel != null)
                      Expanded(
                        child: Text(
                          subtitle ?? trendLabel!,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: .5),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TrendChip extends StatelessWidget {
  final double trend;

  const _TrendChip({required this.trend});

  @override
  Widget build(BuildContext context) {
    final isUp = trend >= 0;
    final color = isUp ? AppColors.success : AppColors.danger;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUp ? Icons.arrow_upward : Icons.arrow_downward,
            size: 11,
            color: color,
          ),
          const SizedBox(width: 2),
          Text(
            '${trend.abs().toStringAsFixed(1)}%',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// A responsive grid of [DashboardCard]s.
///
/// Chooses a column count from the available width rather than a fixed
/// number, so the dashboard stays readable from a 1024px laptop up to a
/// wide shop monitor.
class DashboardCardGrid extends StatelessWidget {
  final List<Widget> cards;
  final double minCardWidth;

  const DashboardCardGrid({
    super.key,
    required this.cards,
    this.minCardWidth = 230,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 16.0;
        final columns = (constraints.maxWidth / (minCardWidth + spacing))
            .floor()
            .clamp(1, cards.isEmpty ? 1 : cards.length);
        final cardWidth =
            (constraints.maxWidth - (columns - 1) * spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards)
              SizedBox(width: cardWidth, child: card),
          ],
        );
      },
    );
  }
}
