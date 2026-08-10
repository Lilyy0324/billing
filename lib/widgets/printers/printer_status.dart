import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// A three-state readiness indicator for a configured printer.
///
/// Distinguishes "not chosen" from "chosen but unreachable", because the
/// fixes are different: one needs a trip to Settings, the other needs
/// someone to switch the printer on.
class PrinterStatusDot extends StatelessWidget {
  final bool isReady;
  final bool isMissing;
  final bool isUnset;
  final bool showLabel;

  const PrinterStatusDot({
    super.key,
    required this.isReady,
    this.isMissing = false,
    this.isUnset = false,
    this.showLabel = true,
  });

  ({Color color, String label}) get _state {
    if (isUnset) {
      return (color: AppColors.textMuted, label: 'Not selected');
    }
    if (isMissing) {
      return (color: AppColors.warning, label: 'Unavailable');
    }
    if (isReady) {
      return (color: AppColors.success, label: 'Ready');
    }
    return (color: AppColors.textMuted, label: 'Unknown');
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: state.color,
            shape: BoxShape.circle,
            boxShadow: isReady
                ? [
                    BoxShadow(
                      color: state.color.withValues(alpha: .4),
                      blurRadius: 5,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
        ),
        if (showLabel) ...[
          const SizedBox(width: 6),
          Text(
            state.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: state.color,
            ),
          ),
        ],
      ],
    );
  }
}

/// A compact banner warning that a printer is not configured.
///
/// Shown above the billing screen and the QR preview, so staff find out
/// before they need to print rather than at the moment a customer is
/// waiting.
class PrinterWarningBanner extends StatelessWidget {
  final String message;
  final VoidCallback? onOpenSettings;

  const PrinterWarningBanner({
    super.key,
    required this.message,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.warning.withValues(alpha: .3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.print_disabled_outlined,
            size: 17,
            color: AppColors.warning,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
          if (onOpenSettings != null) ...[
            const SizedBox(width: 10),
            TextButton(
              onPressed: onOpenSettings,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.warning,
              ),
              child: const Text('Open Settings'),
            ),
          ],
        ],
      ),
    );
  }
}
