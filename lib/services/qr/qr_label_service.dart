import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/mobile.dart';
import '../../models/printer_settings.dart';
import '../../utils/formatters.dart';
import 'qr_generator_service.dart';

/// Builds the printable QR sticker.
///
/// Layout, from the requirement:
///
/// ```
///        MOB-000127        ← internal ID, small, above the QR
///
///       ┌───────────┐
///       │  SQUARE   │
///       │    QR     │
///       └───────────┘
///
///     iPhone 13 · 128 GB    ← optional device line
/// ```
///
/// The page is generated at the exact label size configured in Printer
/// Settings, so the same code drives a 38×25mm roll and a 50×40mm roll
/// without a layout change. The QR box is always square and is sized
/// from whatever vertical space the text leaves, so the symbol never
/// gets squeezed narrower than it is tall.
class QrLabelService {
  static final QrLabelService _instance = QrLabelService._internal();
  factory QrLabelService() => _instance;
  QrLabelService._internal();

  final QrGeneratorService _qr = QrGeneratorService();

  /// PDF points per millimetre (72 dpi / 25.4 mm per inch).
  static const double _mmToPt = PdfPageFormat.mm;

  /// Below roughly this size a QR printed at typical label-printer
  /// resolution stops scanning reliably. Used to warn in the preview
  /// rather than to block printing.
  static const double minReliableQrMm = 12.0;

  /// Page format for a label of the configured size.
  PdfPageFormat pageFormat(PrinterSettings settings) => PdfPageFormat(
        settings.labelWidthMm * _mmToPt,
        settings.labelHeightMm * _mmToPt,
        marginAll: settings.labelMarginMm * _mmToPt,
      );

  /// Edge length of the QR square that will actually be printed, in
  /// millimetres. The preview shows this so the shopkeeper can tell at a
  /// glance whether the loaded label stock is big enough.
  double qrSizeMm(PrinterSettings settings, {required bool withDeviceInfo}) {
    final contentH = settings.labelContentHeightMm;
    final contentW = settings.labelContentWidthMm;

    // Vertical budget: internal ID line, optional device line(s), gaps.
    final textMm = _idLineMm + (withDeviceInfo ? _deviceLineMm : 0) + _gapMm;
    final available = contentH - textMm;

    final side = available < contentW ? available : contentW;
    return side <= 0 ? 0 : side;
  }

  static const double _idLineMm = 3.6;
  static const double _deviceLineMm = 3.0;
  static const double _gapMm = 1.4;

  /// Whether the QR will come out large enough to scan dependably.
  bool isQrLargeEnough(
    PrinterSettings settings, {
    required bool withDeviceInfo,
  }) =>
      qrSizeMm(settings, withDeviceInfo: withDeviceInfo) >= minReliableQrMm;

  /// Builds a label document for one handset.
  ///
  /// [copies] emits the same sticker on consecutive pages, which is how
  /// label printers expect multiple identical labels.
  Future<Uint8List> buildLabel(
    Mobile mobile, {
    required PrinterSettings settings,
    int copies = 1,
  }) =>
      buildLabelSheet([mobile], settings: settings, copies: copies);

  /// Builds one page per handset — used by "print labels for selection"
  /// after a bulk stock intake.
  Future<Uint8List> buildLabelSheet(
    List<Mobile> mobiles, {
    required PrinterSettings settings,
    int copies = 1,
  }) async {
    final doc = pw.Document(
      title: 'QR Labels',
      author: 'Mobile Shop Manager',
    );
    final format = pageFormat(settings);
    final showInfo = settings.labelShowDeviceInfo;

    for (final mobile in mobiles) {
      for (var copy = 0; copy < copies; copy++) {
        doc.addPage(
          pw.Page(
            pageFormat: format,
            build: (context) => _labelBody(mobile, settings, showInfo),
          ),
        );
      }
    }

    return doc.save();
  }

  pw.Widget _labelBody(
    Mobile mobile,
    PrinterSettings settings,
    bool showInfo,
  ) {
    final qrMm = qrSizeMm(settings, withDeviceInfo: showInfo);
    final qrPt = qrMm * _mmToPt;

    return pw.Column(
      mainAxisAlignment: pw.MainAxisAlignment.center,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        // Internal ID — small text, directly above the QR.
        pw.Text(
          mobile.internalId,
          style: pw.TextStyle(
            fontSize: _idLineMm * _mmToPt * 0.72,
            fontWeight: pw.FontWeight.bold,
            letterSpacing: 0.4,
          ),
          textAlign: pw.TextAlign.center,
          maxLines: 1,
        ),
        pw.SizedBox(height: _gapMm * _mmToPt * 0.5),

        // Square QR. `BarcodeWidget` uses the same Barcode instance as
        // the on-screen preview, so what is previewed is what prints.
        pw.SizedBox(
          width: qrPt,
          height: qrPt,
          child: pw.BarcodeWidget(
            barcode: _qr.barcode,
            data: mobile.qrPayload,
            drawText: false,
            padding: pw.EdgeInsets.zero,
            color: PdfColors.black,
          ),
        ),

        if (showInfo) ...[
          pw.SizedBox(height: _gapMm * _mmToPt * 0.5),
          pw.Text(
            _deviceLine(mobile, settings),
            style: pw.TextStyle(
              fontSize: _deviceLineMm * _mmToPt * 0.66,
            ),
            textAlign: pw.TextAlign.center,
            maxLines: 1,
            overflow: pw.TextOverflow.clip,
          ),
        ],
      ],
    );
  }

  String _deviceLine(Mobile mobile, PrinterSettings settings) {
    final parts = <String>[
      mobile.shortName,
      if (mobile.variant.trim().isNotEmpty) mobile.variant.trim(),
      if (mobile.color.trim().isNotEmpty) mobile.color.trim(),
      if (settings.labelShowPrice)
        Formatters.moneyAscii(mobile.sellingPrice),
    ];
    return parts.join(' · ');
  }

  /// A test label, for the "Test Print" button in Printer Settings.
  ///
  /// Uses a clearly fake ID so a stray test sticker can never be mistaken
  /// for a real handset's label.
  Future<Uint8List> buildTestLabel(PrinterSettings settings) async {
    final sample = Mobile(
      internalId: 'MOB-000000',
      imei1: '000000000000000',
      brand: 'Test',
      model: 'Label',
      variant: 'QR Check',
      color: '',
      purchasePrice: 0,
      sellingPrice: 0,
    );
    return buildLabel(sample, settings: settings);
  }
}
