import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../models/bill.dart';
import '../models/mobile.dart';
import '../models/printer_settings.dart';
import '../models/shop_settings.dart';
import '../services/database/hive_service.dart';
import '../services/database/mobile_database_service.dart';
import '../services/printing/printer_discovery_service.dart';
import '../services/printing/qr_printer_service.dart';
import '../services/printing/thermal_printer_service.dart';

/// Printer discovery, selection and job dispatch.
///
/// The UI talks only to this provider: it never constructs a `Printer`,
/// never touches the `printing` plugin, and never learns a printer model
/// name. Everything hardware-specific stays behind the three services
/// this wraps.
class PrinterProvider extends ChangeNotifier {
  final HiveService _hive = HiveService();
  final PrinterDiscoveryService _discovery = PrinterDiscoveryService();
  final QrPrinterService _qrPrinter = QrPrinterService();
  final ThermalPrinterService _thermalPrinter = ThermalPrinterService();
  final MobileDatabaseService _mobiles = MobileDatabaseService();

  PrinterSettings _settings = PrinterSettings.defaults;
  List<Printer> _printers = const [];
  bool _isDiscovering = false;
  bool _canListPrinters = true;
  String? _lastError;

  PrinterSettings get settings => _settings;
  List<Printer> get printers => _printers;
  bool get isDiscovering => _isDiscovering;
  String? get lastError => _lastError;

  /// False on platforms that cannot enumerate printers, so the settings
  /// screen can explain itself rather than showing an empty dropdown.
  bool get canListPrinters => _canListPrinters;

  bool get hasPrinters => _printers.isNotEmpty;

  /// True once discovery has run and found nothing — the trigger for
  /// *"No compatible printer found."*
  bool get foundNoPrinters =>
      _discovery.hasLoaded && _printers.isEmpty && !_isDiscovering;

  bool get isQrPrinterReady =>
      _settings.hasQrPrinter && _discovery.isAvailable(_settings.qrPrinterName);

  bool get isThermalPrinterReady =>
      _settings.hasThermalPrinter &&
      _discovery.isAvailable(_settings.thermalPrinterName);

  /// A stored printer that Windows no longer reports — shown as a warning
  /// next to the dropdown rather than silently reverting the selection.
  bool get isQrPrinterMissing =>
      _settings.hasQrPrinter && !_discovery.isAvailable(_settings.qrPrinterName);

  bool get isThermalPrinterMissing =>
      _settings.hasThermalPrinter &&
      !_discovery.isAvailable(_settings.thermalPrinterName);

  /// Loads stored settings and runs a first discovery pass.
  Future<void> load() async {
    _settings = _hive.getPrinterSettings();
    notifyListeners();
    await refreshPrinters();
  }

  /// Re-queries Windows for installed printers.
  Future<void> refreshPrinters() async {
    _isDiscovering = true;
    _lastError = null;
    notifyListeners();

    try {
      _canListPrinters = await _discovery.canListPrinters();
      _printers = await _discovery.refresh();
    } on PrinterException catch (e) {
      _lastError = e.message;
      _printers = const [];
    } catch (e) {
      _lastError = 'Unable to read the list of installed printers.';
      _printers = const [];
    } finally {
      _isDiscovering = false;
      notifyListeners();
    }
  }

  // ─── Selection ──────────────────────────────────────────────

  Future<void> selectQrPrinter(String? printerName) => _save(
        printerName == null
            ? _settings.copyWith(clearQrPrinter: true)
            : _settings.copyWith(qrPrinterName: printerName),
      );

  Future<void> selectThermalPrinter(String? printerName) => _save(
        printerName == null
            ? _settings.copyWith(clearThermalPrinter: true)
            : _settings.copyWith(thermalPrinterName: printerName),
      );

  Future<void> setLabelSize(double widthMm, double heightMm) => _save(
        _settings.copyWith(labelWidthMm: widthMm, labelHeightMm: heightMm),
      );

  Future<void> setLabelMargin(double marginMm) =>
      _save(_settings.copyWith(labelMarginMm: marginMm));

  Future<void> setThermalWidth(double widthMm) =>
      _save(_settings.copyWith(thermalWidthMm: widthMm));

  Future<void> setLabelShowDeviceInfo(bool value) =>
      _save(_settings.copyWith(labelShowDeviceInfo: value));

  Future<void> setLabelShowPrice(bool value) =>
      _save(_settings.copyWith(labelShowPrice: value));

  Future<void> setAlsoPrintA4Invoice(bool value) =>
      _save(_settings.copyWith(alsoPrintA4Invoice: value));

  Future<void> _save(PrinterSettings updated) async {
    await _hive.savePrinterSettings(updated);
    _settings = updated;
    notifyListeners();
  }

  /// Re-reads from disk after a restore.
  Future<void> reload() async {
    _settings = _hive.getPrinterSettings();
    notifyListeners();
  }

  // ─── QR label jobs ──────────────────────────────────────────

  /// Renders the sticker for preview. Never throws for a missing
  /// printer — a preview should work before one is chosen.
  Future<List<int>> buildLabelPreview(Mobile mobile, {int copies = 1}) =>
      _qrPrinter.buildPreview(mobile, settings: _settings, copies: copies);

  /// Prints a QR sticker and records the reprint in stock history.
  ///
  /// Returns `null` on success or a user-facing message on failure, so
  /// callers can show a snackbar without a try/catch at every call site.
  Future<String?> printQrLabel(
    Mobile mobile, {
    int copies = 1,
    String? performedBy,
  }) async {
    try {
      final printed = await _qrPrinter.printLabel(
        mobile,
        settings: _settings,
        copies: copies,
      );
      if (!printed) return 'Printing was cancelled.';

      await _mobiles.logQrPrinted(
        mobile.internalId,
        copies: copies,
        printerName: _settings.qrPrinterName,
        performedBy: performedBy,
      );
      return null;
    } on PrinterException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to print the QR label. Please try again.';
    }
  }

  Future<String?> printQrLabels(
    List<Mobile> mobiles, {
    int copies = 1,
    String? performedBy,
  }) async {
    try {
      final printed = await _qrPrinter.printLabels(
        mobiles,
        settings: _settings,
        copies: copies,
      );
      if (!printed) return 'Printing was cancelled.';

      for (final mobile in mobiles) {
        await _mobiles.logQrPrinted(
          mobile.internalId,
          copies: copies,
          printerName: _settings.qrPrinterName,
          performedBy: performedBy,
        );
      }
      return null;
    } on PrinterException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to print the QR labels. Please try again.';
    }
  }

  /// Prints via the Windows print dialog, for a one-off on another
  /// printer.
  Future<String?> printQrLabelWithDialog(
    Mobile mobile, {
    int copies = 1,
  }) async {
    try {
      await _qrPrinter.printWithDialog(
        mobile,
        settings: _settings,
        copies: copies,
      );
      return null;
    } catch (_) {
      return 'Unable to open the print dialog.';
    }
  }

  Future<String?> testQrPrint() async {
    try {
      final printed = await _qrPrinter.testPrint(_settings);
      return printed ? null : 'Test print was cancelled.';
    } on PrinterException catch (e) {
      return e.message;
    } catch (_) {
      return 'Test print failed. Please try again.';
    }
  }

  // ─── Thermal receipt jobs ───────────────────────────────────

  Future<List<int>> buildReceiptPreview(
    Bill bill, {
    required ShopSettings shop,
    bool isReprint = false,
  }) =>
      _thermalPrinter.buildReceipt(
        bill,
        shop: shop,
        settings: _settings,
        isReprint: isReprint,
      );

  /// Prints the 80mm receipt. Returns `null` on success, else a message.
  Future<String?> printReceipt(
    Bill bill, {
    required ShopSettings shop,
    bool isReprint = false,
  }) async {
    try {
      final printed = await _thermalPrinter.printBill(
        bill,
        shop: shop,
        settings: _settings,
        isReprint: isReprint,
      );
      return printed ? null : 'Printing was cancelled.';
    } on PrinterException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to print the bill. Please try again.';
    }
  }

  Future<String?> printReceiptWithDialog(
    Bill bill, {
    required ShopSettings shop,
    bool isReprint = false,
  }) async {
    try {
      await _thermalPrinter.printWithDialog(
        bill,
        shop: shop,
        settings: _settings,
        isReprint: isReprint,
      );
      return null;
    } catch (_) {
      return 'Unable to open the print dialog.';
    }
  }

  Future<String?> testThermalPrint(ShopSettings shop) async {
    try {
      final printed =
          await _thermalPrinter.testPrint(shop: shop, settings: _settings);
      return printed ? null : 'Test print was cancelled.';
    } on PrinterException catch (e) {
      return e.message;
    } catch (_) {
      return 'Test print failed. Please try again.';
    }
  }
}
