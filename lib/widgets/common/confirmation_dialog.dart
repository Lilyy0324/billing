import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'app_button.dart';

/// A confirmation dialog for actions that are hard to undo.
///
/// Used before deleting a mobile, restoring a backup, or overriding a
/// reservation. The destructive action is never the default focus, and
/// [requireTypedConfirmation] can demand the user type a word for the
/// genuinely irreversible cases (restore, in particular, replaces the
/// whole database).
class ConfirmationDialog extends StatefulWidget {
  final String title;
  final String message;

  /// Extra detail shown in a tinted box — what exactly will be affected.
  final String? detail;

  final String confirmLabel;
  final String cancelLabel;
  final bool isDestructive;
  final IconData? icon;

  /// When set, Confirm stays disabled until the user types this word.
  final String? requireTypedConfirmation;

  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    this.detail,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.isDestructive = false,
    this.icon,
    this.requireTypedConfirmation,
  });

  /// Shows the dialog. Resolves to `true` only if the user confirmed.
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String? detail,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool isDestructive = false,
    IconData? icon,
    String? requireTypedConfirmation,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: !isDestructive,
      builder: (_) => ConfirmationDialog(
        title: title,
        message: message,
        detail: detail,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        isDestructive: isDestructive,
        icon: icon,
        requireTypedConfirmation: requireTypedConfirmation,
      ),
    );
    return result ?? false;
  }

  /// Shorthand for the common "delete this thing?" case.
  static Future<bool> confirmDelete(
    BuildContext context, {
    required String itemName,
    String? detail,
  }) =>
      show(
        context,
        title: 'Delete $itemName?',
        message: 'Are you sure you want to delete $itemName? '
            'This cannot be undone.',
        detail: detail,
        confirmLabel: 'Delete',
        isDestructive: true,
        icon: Icons.delete_outline,
      );

  @override
  State<ConfirmationDialog> createState() => _ConfirmationDialogState();
}

class _ConfirmationDialogState extends State<ConfirmationDialog> {
  final TextEditingController _typed = TextEditingController();

  bool get _canConfirm {
    final required = widget.requireTypedConfirmation;
    if (required == null) return true;
    return _typed.text.trim().toUpperCase() == required.toUpperCase();
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent =
        widget.isDestructive ? AppColors.danger : theme.colorScheme.primary;

    return AlertDialog(
      icon: widget.icon == null
          ? null
          : Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .1),
                shape: BoxShape.circle,
              ),
              child: Icon(widget.icon, color: accent, size: 22),
            ),
      title: Text(
        widget.title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.message,
              style: const TextStyle(fontSize: 13.5, height: 1.45),
            ),
            if (widget.detail != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .07),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: accent.withValues(alpha: .22)),
                ),
                child: Text(
                  widget.detail!,
                  style: const TextStyle(fontSize: 12.5, height: 1.4),
                ),
              ),
            ],
            if (widget.requireTypedConfirmation != null) ...[
              const SizedBox(height: 16),
              Text(
                'Type ${widget.requireTypedConfirmation} to confirm:',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _typed,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: widget.requireTypedConfirmation,
                ),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      actions: [
        AppButton.secondary(
          text: widget.cancelLabel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        const SizedBox(width: 8),
        AppButton(
          text: widget.confirmLabel,
          variant: widget.isDestructive
              ? AppButtonVariant.danger
              : AppButtonVariant.primary,
          onPressed: _canConfirm
              ? () => Navigator.of(context).pop(true)
              : null,
        ),
      ],
    );
  }
}

/// Shows a result message as a snackbar with consistent styling.
///
/// Centralised so error text looks the same wherever it comes from, and
/// so a raw exception can never reach the user by accident: callers pass
/// a message they wrote, not `e.toString()`.
class AppSnack {
  AppSnack._();

  static void success(BuildContext context, String message) =>
      _show(context, message, AppColors.success, Icons.check_circle_outline);

  static void error(BuildContext context, String message) =>
      _show(context, message, AppColors.danger, Icons.error_outline);

  static void warning(BuildContext context, String message) =>
      _show(context, message, AppColors.warning, Icons.warning_amber_rounded);

  static void info(BuildContext context, String message) =>
      _show(context, message, AppColors.info, Icons.info_outline);

  static void _show(
    BuildContext context,
    String message,
    Color color,
    IconData icon,
  ) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: color,
          duration: Duration(
            seconds: message.length > 80 ? 6 : 4,
          ),
        ),
      );
  }
}
