import 'dart:typed_data';

import 'package:printing/printing.dart';

import '../../models/mobile.dart';
import '../../models/printer_settings.dart';
import '../qr/qr_label_service.dart';
import 'printer_discovery_service.dart';

/// Sends QR stickers to the selected Windows label printer.
///
/// This is a real print path, not a stub: [QrLabelService] renders a PDF
/// page at the exact label size and `Printing.directPrintPdf` hands it to
/// the chosen printer through its Windows driver. Nothing here knows or
/// cares that the shop's printer is a TVS T-650 Plus — the printer is
/// whatever name is stored in [PrinterSettings].
///
/// All printer-specific handling stays inside this class; screens call
/// [printLabel] and show whatever message comes back.
class QrPrinterService {
  static final QrPrinterService _instance = QrPrinterService._internal();
  factory QrPrinterService() => _instance;
  QrPrinterService._internal();

  final QrLabelService _labels = QrLabelService();
  final PrinterDiscoveryService _discovery = PrinterDiscoveryService();

  static const String _role = 'QR/label';

  /// Renders the sticker without printing — used for the on-screen
  /// preview and for "Save label as PDF".
  Future<Uint8List> buildPreview(
    Mobile mobile, {
    required PrinterSettings settings,
    int copies = 1,
  }) =>
      _labels.buildLabel(mobile, settings: settings, copies: copies);

  /// Prints the sticker for one handset.
  ///
  /// Throws [PrinterException] when no label printer is configured or
  /// the configured one is not currently available. Returns `false` if
  /// the platform reported the job as cancelled.
  Future<bool> printLabel(
    Mobile mobile, {
    required PrinterSettings settings,
    int copies = 1,
  }) =>
      printLabels([mobile], settings: settings, copies: copies);

  /// Prints stickers for several handsets in one job — one page each.
  Future<bool> printLabels(
    List<Mobile> mobiles, {
    required PrinterSettings settings,
    int copies = 1,
  }) async {
    if (mobiles.isEmpty) return false;

    final printer =
        await _discovery.require(settings.qrPrinterName, _role);
    final bytes = await _labels.buildLabelSheet(
      mobiles,
      settings: settings,
      copies: copies,
    );

    return _send(
      printer: printer,
      bytes: bytes,
      settings: settings,
      jobName: mobiles.length == 1
          ? 'QR label ${mobiles.first.internalId}'
          : 'QR labels (${mobiles.length})',
    );
  }

  /// Prints a sample sticker, for the Test Print button in Settings.
  Future<bool> testPrint(PrinterSettings settings) async {
    final printer =
        await _discovery.require(settings.qrPrinterName, _role);
    final bytes = await _labels.buildTestLabel(settings);

    return _send(
      printer: printer,
      bytes: bytes,
      settings: settings,
      jobName: 'QR label test print',
    );
  }

  /// Opens the Windows print dialog instead of printing silently, so the
  /// user can pick a different printer or adjust driver options for a
  /// one-off job.
  Future<bool> printWithDialog(
    Mobile mobile, {
    required PrinterSettings settings,
    int copies = 1,
  }) async {
    final bytes = await _labels.buildLabel(
      mobile,
      settings: settings,
      copies: copies,
    );
    return Printing.layoutPdf(
      onLayout: (_) => bytes,
      name: 'QR label ${mobile.internalId}',
      format: _labels.pageFormat(settings),
      dynamicLayout: false,
    );
  }

  Future<bool> _send({
    required Printer printer,
    required Uint8List bytes,
    required PrinterSettings settings,
    required String jobName,
  }) async {
    try {
      return await Printing.directPrintPdf(
        printer: printer,
        onLayout: (_) => bytes,
        name: jobName,
        format: _labels.pageFormat(settings),
        // The document is already laid out at the exact label size.
        // Letting the plugin re-flow it to the driver's default paper is
        // what makes labels come out cropped or scaled, so it is off.
        dynamicLayout: false,
        // Honour the paper size configured in the printer's own Windows
        // driver, which is how label printers are normally set up.
        usePrinterSettings: true,
      );
    } on PrinterException {
      rethrow;
    } catch (e) {
      throw PrinterException(
        'Could not print to "${printer.name}". Check that the printer is '
        'switched on, has labels loaded, and is not showing an error.',
        e,
      );
    }
  }
}
