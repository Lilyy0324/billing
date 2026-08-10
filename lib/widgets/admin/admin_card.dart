import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

/// A financial metric tile for the admin dashboard.
///
/// Visually distinct from [DashboardCard] on purpose — a subtle tinted
/// wash and a small lock marker — so it is immediately obvious which
/// figures on screen are the protected ones. That matters when an admin
/// leaves the screen open and a customer is standing at the counter.
class AdminMetricCard extends StatelessWidget {
  final String label;
  final double amount;
  final IconData icon;
  final Color color;
  final String? subtitle;

  /// Secondary figure shown beneath, e.g. a margin percentage.
  final String? secondaryLabel;
  final String? secondaryValue;

  /// Render as a compact figure (₹4.83L) instead of full digits. Useful
  /// where the tile is narrow and the exact rupee is not the point.
  final bool compact;

  final VoidCallback? onTap;

  const AdminMetricCard({
    super.key,
    required this.label,
    required this.amount,
    required this.icon,
    this.color = AppColors.primary,
    this.subtitle,
    this.secondaryLabel,
    this.secondaryValue,
    this.compact = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color.withValues(alpha: .07),
                color.withValues(alpha: .01),
              ],
            ),
          ),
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
                      color: color.withValues(alpha: .13),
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
                            .withValues(alpha: .58),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.lock_outline,
                    size: 12,
                    color: color.withValues(alpha: .5),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  compact
                      ? Formatters.moneyCompact(amount)
                      : Formatters.money(amount),
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    color: amount < 0 ? AppColors.danger : null,
                  ),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: .5),
                  ),
                ),
              ],
              if (secondaryLabel != null && secondaryValue != null) ...[
                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Text(
                      secondaryLabel!,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .55),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      secondaryValue!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: color,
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

/// The banner shown across the top of every admin screen.
///
/// Serves as a persistent reminder that protected data is on display,
/// and carries the Lock button so it is always one click away.
class AdminModeBanner extends StatelessWidget {
  final VoidCallback onLock;
  final String? warning;

  const AdminModeBanner({
    super.key,
    required this.onLock,
    this.warning,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.primaryDark.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppColors.primaryDark.withValues(alpha: .22),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.admin_panel_settings_outlined,
                size: 17,
                color: AppColors.primaryDark,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Admin mode — financial data is visible on this screen.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onLock,
                icon: const Icon(Icons.lock_outline, size: 15),
                label: const Text('Lock'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryDark,
                ),
              ),
            ],
          ),
        ),
        if (warning != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: .3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 17,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    warning!,
                    style: const TextStyle(fontSize: 12.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
