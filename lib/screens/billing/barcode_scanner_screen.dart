import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../providers/mobile_provider.dart';
import '../../services/scanner/qr_scanner_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/empty_state.dart';
import '../../widgets/mobile/mobile_card.dart';

/// A dedicated scanning window.
///
/// On Windows the scanner is an HID keyboard-wedge device, so there is no
/// camera preview to show and nothing to "open" — the app simply listens
/// for the burst of keystrokes a scan produces. This screen therefore
/// does two things a camera view cannot: it confirms the scanner is
/// working at all, and it keeps a running log of what was scanned.
///
/// That log matters in practice. When a sticker will not read, the
/// question is always "is the scanner broken, or is the code not in the
/// database?" — and the log answers it immediately.
///
/// Returns the selected [Mobile] to the caller when used as a picker.
class BarcodeScannerScreen extends StatefulWidget {
  /// Pop with the scanned handset instead of just displaying it.
  final bool isSelectionMode;

  const BarcodeScannerScreen({super.key, this.isSelectionMode = false});

  static Future<Mobile?> open(BuildContext context) =>
      Navigator.of(context).push<Mobile>(
        MaterialPageRoute(
          builder: (_) => const BarcodeScannerScreen(isSelectionMode: true),
        ),
      );

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

/// One entry in the scan log.
class _ScanEntry {
  final String code;
  final DateTime at;
  final ScanOutcome outcome;
  final Mobile? mobile;

  _ScanEntry({
    required this.code,
    required this.outcome,
    this.mobile,
  }) : at = DateTime.now();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final _manualController = TextEditingController();
  final List<_ScanEntry> _log = [];

  Mobile? _lastFound;

  void _handle(String code) {
    final result = context.read<MobileProvider>().resolveScan(code);

    setState(() {
      _log.insert(
        0,
        _ScanEntry(
          code: code,
          outcome: result.outcome,
          mobile: result.mobile,
        ),
      );
      // Keep the log short; it is a diagnostic aid, not a record.
      if (_log.length > 30) _log.removeLast();
      _lastFound = result.mobile;
    });

    _manualController.clear();

    if (widget.isSelectionMode && result.canProceed) {
      Navigator.of(context).pop(result.mobile);
    }
  }

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScannerListener(
      onScan: _handle,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.isSelectionMode ? 'Scan a Mobile' : 'Scanner',
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _instructions(),
                  const SizedBox(height: 18),
                  _manualEntry(),
                  const SizedBox(height: 18),
                  if (_lastFound != null) ...[
                    _lastResult(),
                    const SizedBox(height: 18),
                  ],
                  Expanded(child: _scanLog()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _instructions() {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: .2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.qr_code_scanner,
            size: 26,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Ready to scan',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  Platform.isWindows
                      ? 'Point your handheld scanner at a QR sticker and '
                          'pull the trigger. The scanner behaves as a '
                          'keyboard, so nothing needs to be clicked '
                          'first — scans are picked up automatically.'
                      : 'Connect a handheld scanner, or type a code below.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: theme.colorScheme.onSurface
                        .withValues(alpha: .62),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _manualEntry() => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AppTextField(
              controller: _manualController,
              label: 'Or type a code',
              hintText: 'Internal ID or IMEI',
              prefixIcon: const Icon(Icons.keyboard_alt_outlined),
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (value) {
                if (value.trim().isNotEmpty) _handle(value.trim());
              },
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: AppButton(
              text: 'Look up',
              icon: Icons.search,
              onPressed: () {
                final value = _manualController.text.trim();
                if (value.isNotEmpty) _handle(value);
              },
            ),
          ),
        ],
      );

  Widget _lastResult() => MobileCard(
        mobile: _lastFound!,
        isSelected: true,
        trailing: widget.isSelectionMode
            ? AppButton(
                text: 'Select',
                size: AppButtonSize.small,
                onPressed: () => Navigator.of(context).pop(_lastFound),
              )
            : null,
      );

  Widget _scanLog() {
    if (_log.isEmpty) {
      return const EmptyState(
        icon: Icons.history,
        title: 'No scans yet',
        message: 'Scanned codes will be listed here with their result, '
            'so you can tell a scanner problem from a missing record.',
      );
    }

    return SectionCard(
      title: 'Scan Log',
      subtitle: 'Most recent first',
      icon: Icons.history,
      padding: EdgeInsets.zero,
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: _log.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
        itemBuilder: (context, i) => _logRow(_log[i]),
      ),
    );
  }

  Widget _logRow(_ScanEntry entry) {
    final theme = Theme.of(context);
    final isOk = entry.outcome == ScanOutcome.found;
    final color = isOk
        ? AppColors.success
        : entry.outcome == ScanOutcome.reserved
            ? AppColors.warning
            : AppColors.danger;

    return ListTile(
      dense: true,
      leading: Icon(
        isOk ? Icons.check_circle_outline : Icons.error_outline,
        size: 17,
        color: color,
      ),
      title: Text(
        entry.code,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      subtitle: Text(
        isOk
            ? entry.mobile!.displayName
            : entry.outcome.message,
        style: TextStyle(fontSize: 11.5, color: color),
      ),
      trailing: Text(
        AppDateUtils.formatTime(entry.at),
        style: TextStyle(
          fontSize: 10.5,
          color: theme.colorScheme.onSurface.withValues(alpha: .42),
        ),
      ),
      onTap: entry.mobile == null
          ? null
          : () => setState(() => _lastFound = entry.mobile),
    );
  }
}
