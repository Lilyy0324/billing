import '../utils/constants.dart';

/// Which Windows printers to use, and the paper they are loaded with.
///
/// Printers are stored **by name**, not by model. The shop's label
/// printer happens to be a TVS T-650 Plus and its receipt printer a TVS
/// CHAMP RP STAR, but nothing in the app checks for those strings: the
/// user picks whatever Windows reports from a dropdown, so swapping in a
/// different printer is a settings change, not a code change.
///
/// A `null` name means "not chosen yet", which the printing services
/// surface as *"Please select a printer in Settings."*
class PrinterSettings {
  /// Windows printer name for QR/label stickers.
  final String? qrPrinterName;

  /// Windows printer name for the 80mm thermal receipt.
  final String? thermalPrinterName;

  /// Label stock size in millimetres.
  final double labelWidthMm;
  final double labelHeightMm;

  /// Receipt roll width in millimetres (80mm = 3 inch, 58mm also common).
  final double thermalWidthMm;

  /// Margin trimmed off each edge of the label, in millimetres. Label
  /// printers vary in how much of the stock they can actually reach.
  final double labelMarginMm;

  /// Print the brand/model/variant line underneath the QR code.
  final bool labelShowDeviceInfo;

  /// Print the selling price on the sticker. Off by default — many shops
  /// do not want a price visible on the handset itself.
  final bool labelShowPrice;

  /// Send the A4 PDF invoice to the printer as well as the receipt.
  final bool alsoPrintA4Invoice;

  const PrinterSettings({
    this.qrPrinterName,
    this.thermalPrinterName,
    this.labelWidthMm = AppConstants.qrLabelWidthMm,
    this.labelHeightMm = AppConstants.qrLabelHeightMm,
    this.thermalWidthMm = AppConstants.thermalWidthMm,
    this.labelMarginMm = 1.5,
    this.labelShowDeviceInfo = true,
    this.labelShowPrice = false,
    this.alsoPrintA4Invoice = false,
  });

  static const PrinterSettings defaults = PrinterSettings();

  bool get hasQrPrinter => (qrPrinterName ?? '').trim().isNotEmpty;
  bool get hasThermalPrinter =>
      (thermalPrinterName ?? '').trim().isNotEmpty;

  /// Usable label area after margins, in millimetres.
  double get labelContentWidthMm =>
      (labelWidthMm - labelMarginMm * 2).clamp(5, labelWidthMm);
  double get labelContentHeightMm =>
      (labelHeightMm - labelMarginMm * 2).clamp(5, labelHeightMm);

  PrinterSettings copyWith({
    String? qrPrinterName,
    bool clearQrPrinter = false,
    String? thermalPrinterName,
    bool clearThermalPrinter = false,
    double? labelWidthMm,
    double? labelHeightMm,
    double? thermalWidthMm,
    double? labelMarginMm,
    bool? labelShowDeviceInfo,
    bool? labelShowPrice,
    bool? alsoPrintA4Invoice,
  }) =>
      PrinterSettings(
        qrPrinterName:
            clearQrPrinter ? null : (qrPrinterName ?? this.qrPrinterName),
        thermalPrinterName: clearThermalPrinter
            ? null
            : (thermalPrinterName ?? this.thermalPrinterName),
        labelWidthMm: labelWidthMm ?? this.labelWidthMm,
        labelHeightMm: labelHeightMm ?? this.labelHeightMm,
        thermalWidthMm: thermalWidthMm ?? this.thermalWidthMm,
        labelMarginMm: labelMarginMm ?? this.labelMarginMm,
        labelShowDeviceInfo:
            labelShowDeviceInfo ?? this.labelShowDeviceInfo,
        labelShowPrice: labelShowPrice ?? this.labelShowPrice,
        alsoPrintA4Invoice: alsoPrintA4Invoice ?? this.alsoPrintA4Invoice,
      );

  Map<String, dynamic> toJson() => {
        'qrPrinterName': qrPrinterName,
        'thermalPrinterName': thermalPrinterName,
        'labelWidthMm': labelWidthMm,
        'labelHeightMm': labelHeightMm,
        'thermalWidthMm': thermalWidthMm,
        'labelMarginMm': labelMarginMm,
        'labelShowDeviceInfo': labelShowDeviceInfo,
        'labelShowPrice': labelShowPrice,
        'alsoPrintA4Invoice': alsoPrintA4Invoice,
      };

  factory PrinterSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return defaults;
    String? s(String key) {
      final v = json[key];
      return v is String && v.trim().isNotEmpty ? v : null;
    }

    double d(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;

    return PrinterSettings(
      qrPrinterName: s('qrPrinterName'),
      thermalPrinterName: s('thermalPrinterName'),
      labelWidthMm: d('labelWidthMm', AppConstants.qrLabelWidthMm),
      labelHeightMm: d('labelHeightMm', AppConstants.qrLabelHeightMm),
      thermalWidthMm: d('thermalWidthMm', AppConstants.thermalWidthMm),
      labelMarginMm: d('labelMarginMm', 1.5),
      labelShowDeviceInfo: json['labelShowDeviceInfo'] as bool? ?? true,
      labelShowPrice: json['labelShowPrice'] as bool? ?? false,
      alsoPrintA4Invoice: json['alsoPrintA4Invoice'] as bool? ?? false,
    );
  }
}

/// Common label stock sizes, offered as presets in Printer Settings.
class LabelPreset {
  final String name;
  final double widthMm;
  final double heightMm;

  const LabelPreset(this.name, this.widthMm, this.heightMm);

  static const List<LabelPreset> all = [
    LabelPreset('38 × 25 mm', 38, 25),
    LabelPreset('40 × 30 mm', 40, 30),
    LabelPreset('50 × 25 mm', 50, 25),
    LabelPreset('50 × 30 mm', 50, 30),
    LabelPreset('50 × 40 mm', 50, 40),
    LabelPreset('60 × 40 mm', 60, 40),
    LabelPreset('75 × 50 mm', 75, 50),
  ];

  String get label => name;
}
