import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mobile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/printer_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/mobile/qr_preview.dart';
import '../../widgets/printers/printer_status.dart';

/// QR sticker preview and print.
///
/// Reached from Save & Generate QR, from the stock table's Reprint
/// action, and from the mobile details screen — one dialog for all three,
/// so the preview and the print path can never diverge.
///
/// The preview is drawn from the same generator and the same label
/// geometry the printer receives, at true relative scale.
class QrLabelDialog extends StatefulWidget {
  final Mobile mobile;

  /// Set when reaching this from a Reprint action, which only changes
  /// the wording.
  final bool isReprint;

  const QrLabelDialog({
    super.key,
    required this.mobile,
    this.isReprint = false,
  });

  static Future<void> show(
    BuildContext context,
    Mobile mobile, {
    bool isReprint = false,
  }) =>
      showDialog<void>(
        context: context,
        builder: (_) => QrLabelDialog(mobile: mobile, isReprint: isReprint),
      );

  @override
  State<QrLabelDialog> createState() => _QrLabelDialogState();
}

class _QrLabelDialogState extends State<QrLabelDialog> {
  int _copies = 1;
  bool _isPrinting = false;

  Future<void> _print({bool useDialog = false}) async {
    setState(() => _isPrinting = true);

    final printer = context.read<PrinterProvider>();
    final performedBy = context.read<AuthProvider>().userName;

    final error = useDialog
        ? await printer.printQrLabelWithDialog(
            widget.mobile,
            copies: _copies,
          )
        : await printer.printQrLabel(
            widget.mobile,
            copies: _copies,
            performedBy: performedBy,
          );

    if (!mounted) return;
    setState(() => _isPrinting = false);

    if (error == null) {
      AppSnack.success(
        context,
        'Sent ${_copies == 1 ? 'the label' : '$_copies labels'} for '
        '${widget.mobile.internalId} to the printer.',
      );
      Navigator.of(context).pop();
    } else {
      AppSnack.error(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final printer = context.watch<PrinterProvider>();
    final settings = printer.settings;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 14, 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color:
                          theme.colorScheme.primary.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.qr_code_2,
                      size: 19,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.isReprint
                              ? 'Reprint QR Sticker'
                              : 'QR Sticker',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${widget.mobile.internalId} · '
                          '${widget.mobile.shortName}',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: .58),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            Padding(
              padding: const EdgeInsets.all(22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Live preview at true label proportions.
                  QrLabelPreview(
                    mobile: widget.mobile,
                    settings: settings,
                    displayWidth: 250,
                  ),
                  const SizedBox(width: 26),
                  Expanded(child: _controls(context, printer)),
                ],
              ),
            ),

            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
              child: Row(
                children: [
                  AppButton.secondary(
                    text: 'Close',
                    onPressed: _isPrinting
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  AppButton.secondary(
                    text: 'Print via dialog…',
                    icon: Icons.open_in_new,
                    tooltip: 'Choose a different printer for this job',
                    onPressed:
                        _isPrinting ? null : () => _print(useDialog: true),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    text: 'Print Sticker',
                    icon: Icons.print,
                    isLoading: _isPrinting,
                    onPressed: printer.isQrPrinterReady && !_isPrinting
                        ? _print
                        : null,
                    tooltip: printer.isQrPrinterReady
                        ? null
                        : 'Select a QR printer in Settings first',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controls(BuildContext context, PrinterProvider printer) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'PRINTER',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: theme.colorScheme.onSurface.withValues(alpha: .45),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                printer.settings.qrPrinterName ?? 'No printer selected',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontStyle: printer.settings.hasQrPrinter
                      ? FontStyle.normal
                      : FontStyle.italic,
                  color: printer.settings.hasQrPrinter
                      ? null
                      : theme.colorScheme.onSurface.withValues(alpha: .5),
                ),
              ),
            ),
            PrinterStatusDot(
              isReady: printer.isQrPrinterReady,
              isMissing: printer.isQrPrinterMissing,
              isUnset: !printer.settings.hasQrPrinter,
              showLabel: false,
            ),
          ],
        ),

        if (!printer.settings.hasQrPrinter) ...[
          const SizedBox(height: 12),
          PrinterWarningBanner(
            message: 'Please select a QR printer in Settings.',
            onOpenSettings: () {
              Navigator.of(context).pop();
              Navigator.pushNamed(context, AppRoutes.printerSettings);
            },
          ),
        ] else if (printer.isQrPrinterMissing) ...[
          const SizedBox(height: 12),
          PrinterWarningBanner(
            message: 'Selected printer is not available. Check it is '
                'switched on, then refresh in Settings.',
            onOpenSettings: () {
              Navigator.of(context).pop();
              Navigator.pushNamed(context, AppRoutes.printerSettings);
            },
          ),
        ],

        const SizedBox(height: 20),
        Text(
          'COPIES',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: theme.colorScheme.onSurface.withValues(alpha: .45),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton.outlined(
              onPressed: _copies > 1
                  ? () => setState(() => _copies--)
                  : null,
              icon: const Icon(Icons.remove, size: 16),
              constraints:
                  const BoxConstraints(minWidth: 34, minHeight: 34),
            ),
            SizedBox(
              width: 52,
              child: Text(
                '$_copies',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton.outlined(
              // Ten is well past any real need and stops a stray
              // keypress emptying the label roll.
              onPressed: _copies < 10
                  ? () => setState(() => _copies++)
                  : null,
              icon: const Icon(Icons.add, size: 16),
              constraints:
                  const BoxConstraints(minWidth: 34, minHeight: 34),
            ),
          ],
        ),

        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.info_outline, size: 14),
                  const SizedBox(width: 7),
                  Text(
                    'QR contents',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: .7),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SelectableText(
                widget.mobile.qrPayload,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Only the internal ID is encoded. Everything else is '
                'looked up from the local database when scanned, so '
                're-pricing this handset never invalidates its sticker.',
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.45,
                  color:
                      theme.colorScheme.onSurface.withValues(alpha: .55),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),
        TextButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            Navigator.pushNamed(context, AppRoutes.printerSettings);
          },
          icon: const Icon(Icons.tune, size: 15),
          label: const Text('Change label size'),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
