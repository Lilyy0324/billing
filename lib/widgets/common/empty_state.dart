import 'package:flutter/material.dart';

import 'app_button.dart';

/// Placeholder shown where a list or table has nothing to display.
///
/// Deliberately distinguishes "nothing here yet" from "nothing matched
/// your search" — see [EmptyState.noResults]. They need different
/// actions: one wants an *add* button, the other a *clear filters*
/// button, and showing the wrong one is a small daily annoyance.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? actionIcon;
  final bool compact;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
    this.compact = false,
  });

  /// "No results" variant, for an active search or filter.
  factory EmptyState.noResults({
    Key? key,
    String? message,
    VoidCallback? onClearFilters,
  }) =>
      EmptyState(
        key: key,
        icon: Icons.search_off_rounded,
        title: 'No matches found',
        message: message ??
            'Nothing matched your search or filters. Try a different '
                'term, or clear the filters to see everything.',
        actionLabel: onClearFilters == null ? null : 'Clear filters',
        actionIcon: Icons.filter_alt_off_outlined,
        onAction: onClearFilters,
      );

  /// Error variant, for a screen that failed to load.
  factory EmptyState.error({
    Key? key,
    required String message,
    VoidCallback? onRetry,
  }) =>
      EmptyState(
        key: key,
        icon: Icons.error_outline_rounded,
        title: 'Something went wrong',
        message: message,
        actionLabel: onRetry == null ? null : 'Try again',
        actionIcon: Icons.refresh,
        onAction: onRetry,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: .45);

    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? 20 : 40),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(compact ? 14 : 20),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: compact ? 26 : 38,
                  color: muted,
                ),
              ),
              SizedBox(height: compact ? 12 : 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 14 : 16,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface.withValues(alpha: .8),
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 7),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: compact ? 12 : 13,
                    height: 1.5,
                    color: muted,
                  ),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                SizedBox(height: compact ? 14 : 20),
                AppButton.secondary(
                  text: actionLabel!,
                  icon: actionIcon,
                  size: compact ? AppButtonSize.small : AppButtonSize.medium,
                  onPressed: onAction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled panel — the standard container for a block of content on a
/// desktop screen.
class SectionCard extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget>? actions;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const SectionCard({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.actions,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 15, 12, 13),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: theme.colorScheme.primary),
                    const SizedBox(width: 9),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title!,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: .55),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ...?actions,
                ],
              ),
            ),
            const Divider(height: 1),
          ],
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// A label/value pair. Used on details screens and bill summaries.
class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isTotal;
  final Color? valueColor;
  final IconData? icon;
  final double labelWidth;

  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.isTotal = false,
    this.valueColor,
    this.icon,
    this.labelWidth = 150,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 14,
                    color:
                        theme.colorScheme.onSurface.withValues(alpha: .45),
                  ),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: isTotal ? 14 : 12.5,
                      fontWeight:
                          isTotal ? FontWeight.w700 : FontWeight.w500,
                      color: isTotal
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurface
                              .withValues(alpha: .6),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(
                fontSize: isTotal ? 16 : 13,
                fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
                color: valueColor ??
                    (isTotal ? theme.colorScheme.primary : null),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
