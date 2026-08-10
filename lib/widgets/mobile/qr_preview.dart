import 'package:flutter/material.dart';

import '../../models/mobile.dart';
import '../../models/printer_settings.dart';
import '../../services/qr/qr_generator_service.dart';
import '../../services/qr/qr_label_service.dart';
import '../../utils/formatters.dart';
import '../../theme/app_colors.dart';

/// Renders a QR code on screen.
///
/// Uses the same [QrGeneratorService] that produces the printed label, so
/// what is previewed is genuinely what gets printed — the preview is not
/// a separate approximation that can drift.
class QrCodeView extends StatelessWidget {
  final String data;
  final double size;
  final Color foreground;
  final Color background;

  const QrCodeView({
    super.key,
    required this.data,
    this.size = 160,
    this.foreground = Colors.black,
    this.background = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    if (!QrGeneratorService().isValidPayload(data)) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(
          child: Icon(Icons.qr_code_2, color: AppColors.textMuted),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: QrPainter(
          data: data,
          foreground: foreground,
          background: background,
        ),
        // A QR is a static image; caching it stops the painter re-running
        // on every unrelated rebuild of the screen around it.
        isComplex: true,
        willChange: false,
      ),
    );
  }
}

/// A to-scale preview of the printed sticker.
///
/// Shows the label at its real proportions with the internal ID above the
/// QR, exactly as [QrLabelService] lays it out. The footer states the
/// physical size and warns when the configured label stock would produce
/// a QR too small to scan reliably — better to find that out here than
/// after printing forty stickers.
class QrLabelPreview extends StatelessWidget {
  final Mobile mobile;
  final PrinterSettings settings;

  /// Display width in logical pixels; height follows the label's aspect
  /// ratio.
  final double displayWidth;

  final bool showSizeInfo;

  const QrLabelPreview({
    super.key,
    required this.mobile,
    required this.settings,
    this.displayWidth = 240,
    this.showSizeInfo = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelService = QrLabelService();
    final showInfo = settings.labelShowDeviceInfo;

    final aspect = settings.labelHeightMm / settings.labelWidthMm;
    final displayHeight = displayWidth * aspect;

    // Scale factor from millimetres to on-screen pixels, so every element
    // keeps its true relative size.
    final pxPerMm = displayWidth / settings.labelWidthMm;
    final qrMm = labelService.qrSizeMm(settings, withDeviceInfo: showInfo);
    final qrPx = (qrMm * pxPerMm).clamp(20.0, displayHeight);
    final isLargeEnough =
        labelService.isQrLargeEnough(settings, withDeviceInfo: showInfo);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // The sticker itself, on a white ground with a dashed edge to
        // read as die-cut label stock.
        Container(
          width: displayWidth,
          height: displayHeight,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.border, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .07),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: EdgeInsets.all(settings.labelMarginMm * pxPerMm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Internal ID — small text, above the QR.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  mobile.internalId,
                  style: TextStyle(
                    fontSize: 3.6 * pxPerMm * 0.72,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: Colors.black,
                    height: 1.1,
                  ),
                ),
              ),
              SizedBox(height: 1.4 * pxPerMm * 0.5),

              QrCodeView(
                data: mobile.qrPayload,
                size: qrPx.toDouble(),
              ),

              if (showInfo) ...[
                SizedBox(height: 1.4 * pxPerMm * 0.5),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _deviceLine(),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 3.0 * pxPerMm * 0.66,
                        color: Colors.black,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        if (showSizeInfo) ...[
          const SizedBox(height: 10),
          Text(
            '${settings.labelWidthMm.toStringAsFixed(0)} × '
            '${settings.labelHeightMm.toStringAsFixed(0)} mm label  ·  '
            'QR ${qrMm.toStringAsFixed(1)} mm',
            style: TextStyle(
              fontSize: 11,
              color: theme.colorScheme.onSurface.withValues(alpha: .55),
            ),
          ),
          if (!isLargeEnough) ...[
            const SizedBox(height: 8),
            Container(
              constraints: BoxConstraints(maxWidth: displayWidth + 60),
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: .3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 15,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This QR may be too small to scan reliably. Use '
                      'larger labels, or turn off the device info line '
                      'in Printer Settings.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .75),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  String _deviceLine() {
    final parts = <String>[
      mobile.shortName,
      if (mobile.variant.trim().isNotEmpty) mobile.variant.trim(),
      if (mobile.color.trim().isNotEmpty) mobile.color.trim(),
      if (settings.labelShowPrice) Formatters.money(mobile.sellingPrice),
    ];
    return parts.join(' · ');
  }
}
