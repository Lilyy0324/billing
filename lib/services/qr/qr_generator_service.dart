import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';

/// Generates QR codes locally.
///
/// Everything here runs in-process using the `barcode` package: no
/// external website, no HTTP request, no cloud QR service. The app works
/// with the network cable unplugged, which is the whole point.
///
/// The generated symbol is always **square** — QR is a square symbology
/// and every entry point below centres it inside the largest square that
/// fits, so a stretched (unscannable) code cannot be produced.
class QrGeneratorService {
  static final QrGeneratorService _instance =
      QrGeneratorService._internal();
  factory QrGeneratorService() => _instance;
  QrGeneratorService._internal();

  /// Medium correction recovers ~15% of a damaged symbol.
  ///
  /// Chosen over High deliberately: stickers on a handset get scuffed but
  /// rarely destroyed, and Medium keeps the module count — and therefore
  /// the printed module size — larger on a 40×30mm label, which matters
  /// far more for scan reliability on a low-DPI label printer.
  static final Barcode _qr = Barcode.qrCode(
    errorCorrectLevel: BarcodeQRCorrectionLevel.medium,
  );

  /// The underlying symbology, shared with the PDF label builder so the
  /// on-screen preview and the printed sticker come from one definition.
  Barcode get barcode => _qr;

  /// Quiet zone required by the QR spec, in modules. Scanners need this
  /// clear margin; without it a reader often will not lock on at all.
  static const int quietZone = 4;

  bool isValidPayload(String data) =>
      data.trim().isNotEmpty && _qr.isValid(data);

  /// Number of modules along one edge of the symbol (21 for version 1,
  /// 25 for version 2, and so on).
  ///
  /// The package does not expose the matrix, so this recovers it from
  /// the layout: `make` emits horizontal runs of same-coloured pixels,
  /// and the QR timing pattern guarantees at least one run exactly one
  /// module wide, so the narrowest bar is one module.
  int moduleCount(String data) {
    final bars = _qr.make(data, width: 1, height: 1).whereType<BarcodeBar>();
    if (bars.isEmpty) return 21;
    final narrowest = bars
        .map((b) => b.width)
        .where((w) => w > 0)
        .fold<double>(double.infinity, (a, b) => a < b ? a : b);
    if (!narrowest.isFinite || narrowest <= 0) return 21;
    return (1 / narrowest).round();
  }

  /// Paints the QR into [size], centred and square, with a quiet zone.
  ///
  /// Non-square boxes get the symbol centred inside the largest square
  /// that fits rather than stretched to fill.
  void paintInto(
    Canvas canvas,
    Size size,
    String data, {
    int quietZoneModules = quietZone,
    Color foreground = const Color(0xFF000000),
  }) {
    if (!isValidPayload(data)) return;

    final modules = moduleCount(data);
    final side = size.shortestSide;
    if (side <= 0) return;

    // Reserve the quiet zone, then draw the symbol into what is left.
    final scale = side / (modules + quietZoneModules * 2);
    final symbolSide = modules * scale;
    if (symbolSide <= 0) return;

    final originX =
        (size.width - side) / 2 + quietZoneModules * scale;
    final originY =
        (size.height - side) / 2 + quietZoneModules * scale;

    final paint = Paint()
      ..color = foreground
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;

    // `make` returns bars already laid out inside symbolSide × symbolSide,
    // so their coordinates only need translating by the quiet-zone origin.
    for (final bar
        in _qr.make(data, width: symbolSide, height: symbolSide)
            .whereType<BarcodeBar>()) {
      if (!bar.black) continue;
      canvas.drawRect(
        Rect.fromLTWH(
          originX + bar.left,
          originY + bar.top,
          // Half a pixel of overlap stops hairline white seams appearing
          // between adjacent rows at fractional scales.
          bar.width + 0.5,
          bar.height + 0.5,
        ),
        paint,
      );
    }
  }

  /// Rasterises the QR to a square PNG.
  ///
  /// Used where an image is genuinely needed. Printing takes the vector
  /// path instead, which stays crisp at any label DPI.
  Future<Uint8List> toPngBytes(
    String data, {
    int pixelSize = 512,
    int quietZoneModules = quietZone,
  }) async {
    if (!isValidPayload(data)) {
      throw ArgumentError('Cannot encode an empty QR payload.');
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(pixelSize.toDouble(), pixelSize.toDouble());

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    paintInto(canvas, size, data, quietZoneModules: quietZoneModules);

    final picture = recorder.endRecording();
    final image = await picture.toImage(pixelSize, pixelSize);
    picture.dispose();

    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (byteData == null) {
      throw StateError('Unable to render the QR code image.');
    }
    return byteData.buffer.asUint8List();
  }

  /// SVG form, for exporting a label to an external label editor.
  String toSvg(String data, {double size = 200}) =>
      _qr.toSvg(data, width: size, height: size, drawText: false);
}

/// Renders a QR code on screen.
///
/// Painting the modules directly keeps the preview identical to what the
/// label service sends to the printer, and avoids pulling in a separate
/// QR widget package.
class QrPainter extends CustomPainter {
  final String data;
  final Color foreground;
  final Color background;
  final int quietZoneModules;

  QrPainter({
    required this.data,
    this.foreground = const Color(0xFF000000),
    this.background = const Color(0xFFFFFFFF),
    this.quietZoneModules = QrGeneratorService.quietZone,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    QrGeneratorService().paintInto(
      canvas,
      size,
      data,
      quietZoneModules: quietZoneModules,
      foreground: foreground,
    );
  }

  @override
  bool shouldRepaint(covariant QrPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.foreground != foreground ||
      oldDelegate.background != background ||
      oldDelegate.quietZoneModules != quietZoneModules;
}
