import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/bill.dart';
import '../../models/shop_settings.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';

/// Builds the A4 PDF invoice.
///
/// This is the "proper" document — for a customer who wants an invoice to
/// keep, or for the shop's own filing. The counter receipt is the 80mm
/// thermal one in `ThermalPrinterService`; both are generated from the
/// same [Bill], so they can never disagree.
///
/// Like the receipt, this never prints purchase price or profit.
class PdfService {
  static final PdfService _instance = PdfService._internal();
  factory PdfService() => _instance;
  PdfService._internal();

  static const PdfColor _accent = PdfColor.fromInt(0xFF1E40AF);
  static const PdfColor _muted = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _rule = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _headerFill = PdfColor.fromInt(0xFFF1F5F9);

  Future<Uint8List> generateBillPdf(
    Bill bill, {
    required ShopSettings shop,
    bool isReprint = false,
  }) async {
    final doc = pw.Document(
      title: 'Invoice ${bill.billNumber}',
      author: shop.shopName,
    );

    final logo = await _loadLogo(shop);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 44),
        footer: (context) => _footer(context, shop),
        build: (context) => [
          _header(bill, shop, logo, isReprint: isReprint),
          pw.SizedBox(height: 20),
          _parties(bill, shop),
          pw.SizedBox(height: 18),
          _itemsTable(bill),
          pw.SizedBox(height: 14),
          _totals(bill),
          pw.SizedBox(height: 24),
          _closing(shop),
        ],
      ),
    );

    return doc.save();
  }

  // ─── Sections ───────────────────────────────────────────────

  pw.Widget _header(
    Bill bill,
    ShopSettings shop,
    pw.MemoryImage? logo, {
    required bool isReprint,
  }) =>
      pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (logo != null) ...[
                      pw.Container(
                        width: 52,
                        height: 52,
                        child: pw.Image(logo, fit: pw.BoxFit.contain),
                      ),
                      pw.SizedBox(width: 12),
                    ],
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            shop.shopName,
                            style: pw.TextStyle(
                              fontSize: 19,
                              fontWeight: pw.FontWeight.bold,
                              color: _accent,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          for (final line in shop.addressLines)
                            pw.Text(
                              line,
                              style: const pw.TextStyle(
                                fontSize: 9,
                                color: _muted,
                              ),
                            ),
                          if (shop.phone.trim().isNotEmpty)
                            pw.Text(
                              'Phone: ${shop.phone}',
                              style: const pw.TextStyle(
                                fontSize: 9,
                                color: _muted,
                              ),
                            ),
                          if (shop.hasEmail)
                            pw.Text(
                              shop.email,
                              style: const pw.TextStyle(
                                fontSize: 9,
                                color: _muted,
                              ),
                            ),
                          if (shop.hasGstin)
                            pw.Text(
                              'GSTIN: ${shop.gstin}',
                              style: const pw.TextStyle(
                                fontSize: 9,
                                color: _muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: _headerFill,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      isReprint ? 'INVOICE (REPRINT)' : 'INVOICE',
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      bill.billNumber,
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: _accent,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      AppDateUtils.formatDateTime(bill.dateTime),
                      style: const pw.TextStyle(fontSize: 9, color: _muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Container(height: 2, color: _accent),
        ],
      );

  pw.Widget _parties(Bill bill, ShopSettings shop) => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'BILL TO',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _muted,
                    letterSpacing: 0.8,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  bill.hasCustomer ? bill.customerName : 'Walk-in customer',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (bill.customerPhone.trim().isNotEmpty)
                  pw.Text(
                    bill.customerPhone,
                    style: const pw.TextStyle(fontSize: 9, color: _muted),
                  ),
              ],
            ),
          ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'PAYMENT',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _muted,
                    letterSpacing: 0.8,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  bill.paymentMethod,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  bill.isFullyPaid
                      ? 'Paid in full'
                      : 'Balance due '
                          '${Formatters.moneyAscii(bill.balanceDue)}',
                  style: pw.TextStyle(
                    fontSize: 9,
                    color: bill.isFullyPaid
                        ? const PdfColor.fromInt(0xFF059669)
                        : const PdfColor.fromInt(0xFFDC2626),
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  /// One row per handset, with the IMEI on its own line beneath the
  /// device name — a second-hand invoice is often used as proof of
  /// ownership, so the IMEI has to be on it.
  pw.Widget _itemsTable(Bill bill) => pw.Table(
        border: pw.TableBorder.all(color: _rule, width: 0.5),
        columnWidths: const {
          0: pw.FixedColumnWidth(26),
          1: pw.FlexColumnWidth(4),
          2: pw.FlexColumnWidth(1.6),
          3: pw.FlexColumnWidth(1.4),
          4: pw.FlexColumnWidth(1.6),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _headerFill),
            children: [
              _headerCell('#'),
              _headerCell('Device'),
              _headerCell('Price', align: pw.TextAlign.right),
              _headerCell('Discount', align: pw.TextAlign.right),
              _headerCell('Amount', align: pw.TextAlign.right),
            ],
          ),
          for (var i = 0; i < bill.items.length; i++)
            pw.TableRow(
              children: [
                _cell('${i + 1}'),
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        bill.items[i].displayName,
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'ID: ${bill.items[i].mobileInternalId}   '
                        'IMEI: ${bill.items[i].imei1}'
                        '${(bill.items[i].imei2 ?? '').trim().isEmpty
                            ? ''
                            : ' / ${bill.items[i].imei2}'}',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: _muted,
                        ),
                      ),
                    ],
                  ),
                ),
                _cell(
                  Formatters.moneyAscii(bill.items[i].price),
                  align: pw.TextAlign.right,
                ),
                _cell(
                  bill.items[i].lineDiscount > 0
                      ? '-${Formatters.moneyAscii(
                          bill.items[i].lineDiscount)}'
                      : '—',
                  align: pw.TextAlign.right,
                ),
                _cell(
                  Formatters.moneyAscii(bill.items[i].total),
                  align: pw.TextAlign.right,
                  bold: true,
                ),
              ],
            ),
        ],
      );

  pw.Widget _totals(Bill bill) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.end,
        children: [
          pw.SizedBox(
            width: 230,
            child: pw.Column(
              children: [
                _totalRow('Subtotal', bill.subtotal),
                if (bill.discount > 0)
                  _totalRow('Discount', -bill.discount),
                if (bill.taxPercentage > 0)
                  _totalRow(
                    'Tax (${bill.taxPercentage.toStringAsFixed(
                      bill.taxPercentage.truncateToDouble() ==
                              bill.taxPercentage
                          ? 0
                          : 2,
                    )}%)',
                    bill.taxAmount,
                  ),
                pw.SizedBox(height: 4),
                pw.Container(height: 1, color: _rule),
                pw.SizedBox(height: 6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'TOTAL',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      Formatters.moneyAscii(bill.grandTotal),
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: _accent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );

  pw.Widget _closing(ShopSettings shop) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(
            child: pw.Text(
              shop.billFooter,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: _accent,
              ),
            ),
          ),
          if (shop.hasTerms) ...[
            pw.SizedBox(height: 14),
            pw.Text(
              'Terms & Conditions',
              style: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: _muted,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              shop.billTerms,
              style: const pw.TextStyle(fontSize: 8, color: _muted),
            ),
          ],
          pw.SizedBox(height: 10),
          pw.Text(
            'All goods sold are second-hand and are supplied as inspected. '
            'Please retain this invoice — the IMEI above identifies the '
            'exact handset supplied.',
            style: const pw.TextStyle(fontSize: 7.5, color: _muted),
          ),
        ],
      );

  pw.Widget _footer(pw.Context context, ShopSettings shop) => pw.Container(
        alignment: pw.Alignment.center,
        margin: const pw.EdgeInsets.only(top: 10),
        child: pw.Text(
          '${shop.shopName}  ·  Page ${context.pageNumber} of '
          '${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
      );

  // ─── Output ─────────────────────────────────────────────────

  /// Opens the system print dialog with the invoice.
  Future<bool> printBill(
    Bill bill, {
    required ShopSettings shop,
    bool isReprint = false,
  }) async {
    final bytes = await generateBillPdf(
      bill,
      shop: shop,
      isReprint: isReprint,
    );
    return Printing.layoutPdf(
      onLayout: (_) => bytes,
      name: 'Invoice_${bill.billNumber}',
      format: PdfPageFormat.a4,
    );
  }

  /// Shares/saves the invoice as a PDF file.
  Future<void> shareBill(Bill bill, {required ShopSettings shop}) async {
    final bytes = await generateBillPdf(bill, shop: shop);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Invoice_${bill.billNumber}.pdf',
    );
  }

  /// Writes the invoice to a specific path, for "Save as…".
  Future<File> saveToFile(
    Bill bill, {
    required ShopSettings shop,
    required String path,
  }) async {
    final bytes = await generateBillPdf(bill, shop: shop);
    final file = File(path);
    await file.parent.create(recursive: true);
    return file.writeAsBytes(bytes, flush: true);
  }

  // ─── Primitives ─────────────────────────────────────────────

  /// Loads the shop logo, tolerating a path that no longer resolves —
  /// a missing logo must not stop an invoice from printing.
  Future<pw.MemoryImage?> _loadLogo(ShopSettings shop) async {
    if (!shop.hasLogo) return null;
    try {
      final file = File(shop.logoPath!);
      if (!await file.exists()) return null;
      return pw.MemoryImage(await file.readAsBytes());
    } catch (_) {
      return null;
    }
  }

  pw.Widget _headerCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 9,
            color: _muted,
            letterSpacing: 0.5,
          ),
        ),
      );

  pw.Widget _cell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );

  pw.Widget _totalRow(String label, double amount) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
            pw.Text(
              amount < 0
                  ? '-${Formatters.moneyAscii(amount.abs())}'
                  : Formatters.moneyAscii(amount),
              style: const pw.TextStyle(fontSize: 10),
            ),
          ],
        ),
      );
}
