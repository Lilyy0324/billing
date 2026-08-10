import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

enum AppButtonVariant { primary, secondary, danger, success, text }

enum AppButtonSize { small, medium, large }

/// The standard button.
///
/// Wraps the Material buttons so every call site gets the same padding,
/// the same loading behaviour, and — importantly for a POS — a button
/// that keeps its width while it is busy, so the layout does not jump
/// mid-transaction.
class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool isLoading;
  final bool fullWidth;
  final String? tooltip;

  const AppButton({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  });

  const AppButton.secondary({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.danger({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  }) : variant = AppButtonVariant.danger;

  const AppButton.success({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.fullWidth = false,
    this.tooltip,
  }) : variant = AppButtonVariant.success;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onPressed != null && !isLoading;

    final padding = switch (size) {
      AppButtonSize.small =>
        const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      AppButtonSize.medium =>
        const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      AppButtonSize.large =>
        const EdgeInsets.symmetric(horizontal: 28, vertical: 19),
    };

    final fontSize = switch (size) {
      AppButtonSize.small => 12.5,
      AppButtonSize.medium => 13.5,
      AppButtonSize.large => 15.0,
    };

    final iconSize = switch (size) {
      AppButtonSize.small => 15.0,
      AppButtonSize.medium => 17.0,
      AppButtonSize.large => 19.0,
    };

    final background = switch (variant) {
      AppButtonVariant.primary => theme.colorScheme.primary,
      AppButtonVariant.danger => AppColors.danger,
      AppButtonVariant.success => AppColors.success,
      AppButtonVariant.secondary || AppButtonVariant.text =>
        Colors.transparent,
    };

    final foreground = switch (variant) {
      AppButtonVariant.secondary => theme.colorScheme.onSurface,
      AppButtonVariant.text => theme.colorScheme.primary,
      _ => Colors.white,
    };

    // A spinner sized to the text it replaces, so the button does not
    // resize when a save starts.
    final child = isLoading
        ? SizedBox(
            height: fontSize + 3,
            width: fontSize + 3,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(foreground),
            ),
          )
        : Row(
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: iconSize),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );

    final style = ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? background.withValues(alpha: .38)
            : background,
      ),
      foregroundColor: WidgetStatePropertyAll(foreground),
      padding: WidgetStatePropertyAll(padding),
      elevation: const WidgetStatePropertyAll(0),
      side: variant == AppButtonVariant.secondary
          ? WidgetStatePropertyAll(
              BorderSide(color: theme.colorScheme.outline),
            )
          : null,
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      minimumSize: const WidgetStatePropertyAll(Size(0, 0)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );

    final button = variant == AppButtonVariant.text
        ? TextButton(
            onPressed: enabled ? onPressed : null,
            style: style,
            child: child,
          )
        : ElevatedButton(
            onPressed: enabled ? onPressed : null,
            style: style,
            child: child,
          );

    final sized = fullWidth
        ? SizedBox(width: double.infinity, child: button)
        : button;

    return tooltip == null
        ? sized
        : Tooltip(message: tooltip!, child: sized);
  }
}

/// A compact icon-only action, for table rows and toolbars.
class AppIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final Color? color;
  final double size;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.color,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: size),
      color: color,
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      padding: EdgeInsets.zero,
      splashRadius: 18,
    );
  }
}
