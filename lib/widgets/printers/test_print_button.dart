import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../common/app_button.dart';

/// A "Test Print" button that reports its own outcome inline.
///
/// Test printing is the one action where the result matters more than
/// the click, so the button keeps the last result next to itself instead
/// of relying on a snackbar that has already vanished by the time the
/// user looks at the printer.
class TestPrintButton extends StatefulWidget {
  /// Runs the test. Returns `null` on success, or a user-facing message.
  final Future<String?> Function() onTest;

  final String label;
  final bool enabled;

  /// Why the button is disabled, shown as a tooltip.
  final String? disabledReason;

  const TestPrintButton({
    super.key,
    required this.onTest,
    this.label = 'Test Print',
    this.enabled = true,
    this.disabledReason,
  });

  @override
  State<TestPrintButton> createState() => _TestPrintButtonState();
}

class _TestPrintButtonState extends State<TestPrintButton> {
  bool _isPrinting = false;
  String? _error;
  bool _succeeded = false;

  Future<void> _run() async {
    setState(() {
      _isPrinting = true;
      _error = null;
      _succeeded = false;
    });

    final error = await widget.onTest();

    if (!mounted) return;
    setState(() {
      _isPrinting = false;
      _error = error;
      _succeeded = error == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppButton.secondary(
          text: widget.label,
          icon: Icons.print_outlined,
          size: AppButtonSize.small,
          isLoading: _isPrinting,
          tooltip: widget.enabled ? null : widget.disabledReason,
          onPressed: widget.enabled && !_isPrinting ? _run : null,
        ),
        if (_succeeded) ...[
          const SizedBox(height: 8),
          const _Result(
            color: AppColors.success,
            icon: Icons.check_circle_outline,
            text: 'Sent to the printer. Check the output.',
          ),
        ] else if (_error != null) ...[
          const SizedBox(height: 8),
          _Result(
            color: AppColors.danger,
            icon: Icons.error_outline,
            text: _error!,
          ),
        ],
      ],
    );
  }
}

class _Result extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;

  const _Result({
    required this.color,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: .26)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontSize: 11.5, height: 1.4, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
