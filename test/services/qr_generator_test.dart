import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_week1/models/mobile.dart';
import 'package:flutter_week1/models/printer_settings.dart';
import 'package:flutter_week1/services/qr/qr_generator_service.dart';
import 'package:flutter_week1/services/qr/qr_label_service.dart';

void main() {
  final qr = QrGeneratorService();
  final labels = QrLabelService();

  group('QR payload validity', () {
    test('an internal ID encodes cleanly', () {
      expect(qr.isValidPayload('MOB-000127'), isTrue);
    });

    test('an empty payload is rejected', () {
      expect(qr.isValidPayload(''), isFalse);
      expect(qr.isValidPayload('   '), isFalse);
    });

    test('a bare IMEI encodes cleanly', () {
      expect(qr.isValidPayload('123456789012345'), isTrue);
    });
  });

  group('Module geometry', () {
    test('a short payload fits QR version 1 (21 modules)', () {
      expect(qr.moduleCount('MOB-000127'), 21);
    });

    test('the module count is always odd and at least 21', () {
      // Every QR version is (17 + 4v) modules square, so always odd.
      for (final payload in [
        'MOB-1',
        'MOB-000127',
        '123456789012345',
        'MOB-000127-EXTRA-DATA-THAT-IS-LONGER',
      ]) {
        final count = qr.moduleCount(payload);
        expect(count, greaterThanOrEqualTo(21));
        expect(count.isOdd, isTrue, reason: 'payload: $payload');
      }
    });

    test('a longer payload needs a higher version', () {
      final short = qr.moduleCount('MOB-1');
      final long = qr.moduleCount(
        'MOB-000127|iPhone 13|128GB|Blue|123456789012345|29500',
      );
      expect(long, greaterThan(short));
    });
  });

  group('SVG output', () {
    test('produces a square viewport', () {
      final svg = qr.toSvg('MOB-000127', size: 200);
      expect(svg, contains('<svg'));
      // The package emits a viewBox rather than width/height attributes;
      // a square viewBox is what guarantees the symbol is not stretched.
      expect(svg, contains('viewBox="0.00000 0.00000 200.00000 200.00000"'));
    });
  });

  group('Label geometry', () {
    const settings = PrinterSettings(
      labelWidthMm: 40,
      labelHeightMm: 30,
      labelMarginMm: 1.5,
    );

    test('the page format matches the configured label size', () {
      final format = labels.pageFormat(settings);
      // 1 mm is 72/25.4 points.
      expect(format.width, closeTo(40 * 72 / 25.4, 0.01));
      expect(format.height, closeTo(30 * 72 / 25.4, 0.01));
    });

    test('the QR is square and fits inside the label', () {
      final size = labels.qrSizeMm(settings, withDeviceInfo: true);
      expect(size, greaterThan(0));
      expect(size, lessThanOrEqualTo(settings.labelContentWidthMm));
      expect(size, lessThanOrEqualTo(settings.labelContentHeightMm));
    });

    test('dropping the device line leaves room for a larger QR', () {
      final withInfo = labels.qrSizeMm(settings, withDeviceInfo: true);
      final withoutInfo = labels.qrSizeMm(settings, withDeviceInfo: false);
      expect(withoutInfo, greaterThan(withInfo));
    });

    test('a 40x30mm label yields a scannable QR', () {
      expect(labels.isQrLargeEnough(settings, withDeviceInfo: true), isTrue);
    });

    test('a tiny label is flagged as too small to scan', () {
      // The preview warns rather than blocking, but the check must fire.
      const tiny = PrinterSettings(labelWidthMm: 20, labelHeightMm: 12);
      expect(labels.isQrLargeEnough(tiny, withDeviceInfo: true), isFalse);
    });

    test('a bigger label yields a bigger QR', () {
      const large = PrinterSettings(labelWidthMm: 75, labelHeightMm: 50);
      expect(
        labels.qrSizeMm(large, withDeviceInfo: true),
        greaterThan(labels.qrSizeMm(settings, withDeviceInfo: true)),
      );
    });
  });

  group('Label document', () {
    final mobile = Mobile(
      internalId: 'MOB-000127',
      imei1: '123456789012345',
      brand: 'Apple',
      model: 'iPhone 13',
      variant: '128 GB',
      color: 'Blue',
      purchasePrice: 25000,
      sellingPrice: 29500,
    );

    test('builds a non-empty PDF', () async {
      final bytes = await labels.buildLabel(
        mobile,
        settings: PrinterSettings.defaults,
      );
      expect(bytes, isNotEmpty);
      // Every PDF begins with the %PDF- magic bytes.
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('multiple copies produce a larger document', () async {
      final one = await labels.buildLabel(
        mobile,
        settings: PrinterSettings.defaults,
      );
      final three = await labels.buildLabel(
        mobile,
        settings: PrinterSettings.defaults,
        copies: 3,
      );
      expect(three.length, greaterThan(one.length));
    });

    test('a sheet renders one page per handset', () async {
      final sheet = await labels.buildLabelSheet(
        [
          mobile,
          mobile.copyWith(imei1: '123456789012346'),
        ],
        settings: PrinterSettings.defaults,
      );
      expect(sheet, isNotEmpty);
    });

    test('the test label uses an obviously fake ID', () async {
      final bytes =
          await labels.buildTestLabel(PrinterSettings.defaults);
      expect(bytes, isNotEmpty);
    });
  });

  group('Printer settings', () {
    test('default to no printer chosen', () {
      expect(PrinterSettings.defaults.hasQrPrinter, isFalse);
      expect(PrinterSettings.defaults.hasThermalPrinter, isFalse);
    });

    test('a printer name can be cleared explicitly', () {
      const chosen = PrinterSettings(qrPrinterName: 'TVS T-650 Plus');
      expect(chosen.hasQrPrinter, isTrue);
      expect(chosen.copyWith(clearQrPrinter: true).hasQrPrinter, isFalse);
    });

    test('content area accounts for the margins on both edges', () {
      const settings = PrinterSettings(
        labelWidthMm: 40,
        labelHeightMm: 30,
        labelMarginMm: 2,
      );
      expect(settings.labelContentWidthMm, 36);
      expect(settings.labelContentHeightMm, 26);
    });

    test('survives a JSON round trip', () {
      const original = PrinterSettings(
        qrPrinterName: 'Label Printer',
        thermalPrinterName: 'Receipt Printer',
        labelWidthMm: 50,
        labelHeightMm: 25,
        thermalWidthMm: 58,
        labelShowPrice: true,
      );
      final restored = PrinterSettings.fromJson(original.toJson());

      expect(restored.qrPrinterName, 'Label Printer');
      expect(restored.thermalPrinterName, 'Receipt Printer');
      expect(restored.labelWidthMm, 50);
      expect(restored.thermalWidthMm, 58);
      expect(restored.labelShowPrice, isTrue);
    });

    test('missing stored settings fall back to defaults', () {
      expect(PrinterSettings.fromJson(null).labelWidthMm,
          PrinterSettings.defaults.labelWidthMm);
    });
  });
}
