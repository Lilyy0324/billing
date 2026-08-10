import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/bill.dart';
import '../../models/printer_settings.dart';
import '../../models/shop_settings.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import 'printer_discovery_service.dart';

/// Builds and prints the 80mm customer receipt.
///
/// The receipt is generated as a PDF page exactly one roll-width wide
/// with an unbounded height, then handed to the selected Windows printer
/// through its driver. That is the reliable route for a driver-installed
/// thermal printer like the shop's TVS CHAMP RP STAR — but the printer
/// name comes from settings, so any installed 80mm printer works.
///
/// What the receipt deliberately does **not** contain: purchase price,
/// profit, or margin. Those exist on the bill data and are visible only
/// through the admin-protected reports.
class ThermalPrinterService {
  static final ThermalPrinterService _instance =
      ThermalPrinterService._internal();
  factory ThermalPrinterService() => _instance;
  ThermalPrinterService._internal();

  final PrinterDiscoveryService _discovery = PrinterDiscoveryService();

  static const String _role = 'thermal bill';
  static const double _mm = PdfPageFormat.mm;

  /// Roll page format: fixed width, height driven by content.
  ///
  /// The 4mm side margin keeps text inside the printable area of a
  /// typical 80mm head, which cannot reach the full paper width.
  PdfPageFormat pageFormat(PrinterSettings settings) => PdfPageFormat(
        settings.thermalWidthMm * _mm,
        double.infinity,
        marginLeft: 4 * _mm,
        marginRight: 4 * _mm,
        marginTop: 5 * _mm,
        marginBottom: 8 * _mm,
      );

  // ─── Type scale ─────────────────────────────────────────────
  // Thermal heads render small type poorly, so the scale is coarse and
  // leans on bold rather than size for emphasis.

  static const double _fsShop = 12;
  static const double _fsHeading = 9;
  static const double _fsBody = 8;
  static const double _fsSmall = 7;
  static const double _fsTotal = 11;

  /// Renders the receipt without printing — used by the preview pane.
  Future<Uint8List> buildReceipt(
    Bill bill, {
    required ShopSettings shop,
    required PrinterSettings settings,
    bool isReprint = false,
  }) async {
    final doc = pw.Document(
      title: 'Receipt ${bill.billNumber}',
      author: shop.shopName,
    );

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat(settings),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            ..._header(shop),
            _rule(),
            ..._billMeta(bill, isReprint: isReprint),
            if (bill.hasCustomer) ...[
              _rule(),
              ..._customer(bill),
            ],
            _rule(),
            ..._items(bill),
            _rule(),
            ..._totals(bill),
            _rule(),
            ..._payment(bill),
            _rule(),
            ..._footer(shop),
          ],
        ),
      ),
    );

    return doc.save();
  }

  /// Prints the receipt to the configured thermal printer.
  ///
  /// Throws [PrinterException] with a message suitable for showing
  /// directly to the user.
  Future<bool> printBill(
    Bill bill, {
    required ShopSettings shop,
    required PrinterSettings settings,
    bool isReprint = false,
  }) async {
    final printer =
        await _discovery.require(settings.thermalPrinterName, _role);
    final bytes = await buildReceipt(
      bill,
      shop: shop,
      settings: settings,
      isReprint: isReprint,
    );

    return _send(
      printer: printer,
      bytes: bytes,
      settings: settings,
      jobName: 'Receipt ${bill.billNumber}',
    );
  }

  /// Opens the Windows print dialog rather than printing silently.
  Future<bool> printWithDialog(
    Bill bill, {
    required ShopSettings shop,
    required PrinterSettings settings,
    bool isReprint = false,
  }) async {
    final bytes = await buildReceipt(
      bill,
      shop: shop,
      settings: settings,
      isReprint: isReprint,
    );
    return Printing.layoutPdf(
      onLayout: (_) => bytes,
      name: 'Receipt ${bill.billNumber}',
      format: pageFormat(settings),
      dynamicLayout: false,
    );
  }

  /// Test print for Printer Settings: exercises the full width of the
  /// roll so the user can confirm alignment and paper size.
  Future<bool> testPrint({
    required ShopSettings shop,
    required PrinterSettings settings,
  }) async {
    final printer =
        await _discovery.require(settings.thermalPrinterName, _role);

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: pageFormat(settings),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            _centred(shop.shopName, size: _fsShop, bold: true),
            pw.SizedBox(height: 4),
            _centred('PRINTER TEST', size: _fsHeading, bold: true),
            pw.SizedBox(height: 6),
            _rule(),
            _row('Printer', printer.name),
            _row('Paper width',
                '${settings.thermalWidthMm.toStringAsFixed(0)} mm'),
            _row('Date', AppDateUtils.formatDateTime(DateTime.now())),
            _rule(),
            pw.SizedBox(height: 4),
            // A full-width ruler: if the right edge is clipped, the roll
            // width in settings does not match the loaded paper.
            pw.Text(
              '||||||||||||||||||||||||||||||||||||||||||||||||',
              style: const pw.TextStyle(fontSize: _fsSmall),
            ),
            pw.SizedBox(height: 2),
            _centred(
              'If the bars above are cut off, adjust the paper '
              'width in Printer Settings.',
              size: _fsSmall,
            ),
            pw.SizedBox(height: 8),
            _centred('Test completed', size: _fsBody, bold: true),
          ],
        ),
      ),
    );

    return _send(
      printer: printer,
      bytes: await doc.save(),
      settings: settings,
      jobName: 'Thermal printer test',
    );
  }

  // ─── Sections ───────────────────────────────────────────────

  List<pw.Widget> _header(ShopSettings shop) => [
        _centred(shop.shopName, size: _fsShop, bold: true),
        pw.SizedBox(height: 2),
        for (final line in shop.addressLines)
          _centred(line, size: _fsSmall),
        if (shop.phone.trim().isNotEmpty)
          _centred('Ph: ${shop.phone}', size: _fsSmall),
        if (shop.hasEmail) _centred(shop.email, size: _fsSmall),
        if (shop.hasGstin)
          _centred('GSTIN: ${shop.gstin}', size: _fsSmall),
        pw.SizedBox(height: 4),
      ];

  List<pw.Widget> _billMeta(Bill bill, {required bool isReprint}) => [
        if (isReprint) ...[
          _centred('*** REPRINT ***', size: _fsSmall, bold: true),
          pw.SizedBox(height: 2),
        ],
        _row('Bill No', bill.billNumber, bold: true),
        _row('Date', AppDateUtils.formatDate(bill.dateTime)),
        _row('Time', AppDateUtils.formatTime(bill.dateTime)),
      ];

  List<pw.Widget> _customer(Bill bill) => [
        _label('CUSTOMER'),
        _row('Name', bill.customerName),
        if (bill.customerPhone.trim().isNotEmpty)
          _row('Phone', bill.customerPhone),
      ];

  /// One block per handset.
  ///
  /// A column layout is used rather than a table: an 80mm roll is far too
  /// narrow to fit a device name, IMEI and price on one line, and IMEI is
  /// the field a customer is most likely to need later.
  List<pw.Widget> _items(Bill bill) {
    final widgets = <pw.Widget>[_label('ITEMS')];

    for (var i = 0; i < bill.items.length; i++) {
      final item = bill.items[i];
      if (i > 0) {
        widgets.add(pw.SizedBox(height: 3));
      }
      widgets.addAll([
        pw.Text(
          '${i + 1}. ${item.shortName}',
          style: pw.TextStyle(
            fontSize: _fsBody,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        if (item.variant.trim().isNotEmpty || item.color.trim().isNotEmpty)
          pw.Text(
            [
              if (item.variant.trim().isNotEmpty) item.variant.trim(),
              if (item.color.trim().isNotEmpty) item.color.trim(),
            ].join(' / '),
            style: const pw.TextStyle(fontSize: _fsSmall),
          ),
        _row('ID', item.mobileInternalId, size: _fsSmall),
        _row('IMEI', item.imei1, size: _fsSmall),
        if ((item.imei2 ?? '').trim().isNotEmpty)
          _row('IMEI 2', item.imei2!, size: _fsSmall),
        if (item.lineDiscount > 0) ...[
          _row('Price', Formatters.moneyAscii(item.price), size: _fsSmall),
          _row('Discount', '-${Formatters.moneyAscii(item.lineDiscount)}',
              size: _fsSmall),
        ],
        _amountRow('Amount', item.total, bold: true),
      ]);
    }

    return widgets;
  }

  List<pw.Widget> _totals(Bill bill) => [
        _amountRow('Subtotal', bill.subtotal),
        if (bill.discount > 0)
          _amountRow('Discount', -bill.discount),
        if (bill.taxPercentage > 0)
          _amountRow(
            'Tax (${bill.taxPercentage.toStringAsFixed(bill.taxPercentage
                    .truncateToDouble() == bill.taxPercentage ? 0 : 2)}%)',
            bill.taxAmount,
          ),
        pw.SizedBox(height: 2),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'TOTAL',
              style: pw.TextStyle(
                fontSize: _fsTotal,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              Formatters.moneyAscii(bill.grandTotal),
              style: pw.TextStyle(
                fontSize: _fsTotal,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ];

  List<pw.Widget> _payment(Bill bill) => [
        _row('Payment', bill.paymentMethod),
        if (!bill.isFullyPaid) ...[
          _amountRow('Paid', bill.amountPaid),
          _amountRow('Balance Due', bill.balanceDue, bold: true),
        ],
      ];

  List<pw.Widget> _footer(ShopSettings shop) => [
        pw.SizedBox(height: 4),
        _centred(shop.billFooter, size: _fsBody, bold: true),
        if (shop.hasTerms) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            shop.billTerms,
            style: const pw.TextStyle(fontSize: _fsSmall),
            textAlign: pw.TextAlign.center,
          ),
        ],
        pw.SizedBox(height: 6),
        _centred(
          'Goods sold are second-hand. Please retain this bill.',
          size: _fsSmall,
        ),
      ];

  // ─── Primitives ─────────────────────────────────────────────

  pw.Widget _rule() => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Container(
          height: 0.7,
          color: PdfColors.black,
        ),
      );

  pw.Widget _label(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: _fsSmall,
            fontWeight: pw.FontWeight.bold,
            letterSpacing: 0.6,
          ),
        ),
      );

  pw.Widget _centred(String text, {double size = _fsBody, bool bold = false}) =>
      pw.Center(
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: size,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );

  pw.Widget _row(
    String label,
    String value, {
    double size = _fsBody,
    bool bold = false,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 1),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 52,
              child: pw.Text(
                label,
                style: pw.TextStyle(fontSize: size),
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: size,
                  fontWeight:
                      bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      );

  pw.Widget _amountRow(String label, double amount, {bool bold = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 1),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: _fsBody,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Text(
              amount < 0
                  ? '-${Formatters.moneyAscii(amount.abs())}'
                  : Formatters.moneyAscii(amount),
              style: pw.TextStyle(
                fontSize: _fsBody,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ],
        ),
      );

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
        format: pageFormat(settings),
        // The receipt is already laid out for the roll; re-flowing it to
        // the driver's default paper is what produces A4-sized receipts
        // with a tiny strip of text at the top.
        dynamicLayout: false,
        usePrinterSettings: true,
      );
    } on PrinterException {
      rethrow;
    } catch (e) {
      throw PrinterException(
        'Could not print to "${printer.name}". Check that the printer is '
        'switched on, has paper, and the cover is closed.',
        e,
      );
    }
  }
}
