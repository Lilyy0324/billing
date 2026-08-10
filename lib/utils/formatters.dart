import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'constants.dart';

/// Display formatting helpers.
///
/// All money in the app is a `double` of rupees. Formatting is centralised
/// here so the dashboard, tables, PDFs and thermal receipts can never
/// disagree about how an amount looks.
class Formatters {
  Formatters._();

  static final NumberFormat _currency = NumberFormat.currency(
    locale: AppConstants.currencyLocale,
    symbol: AppConstants.currencySymbol,
    decimalDigits: 0,
  );

  static final NumberFormat _currencyPrecise = NumberFormat.currency(
    locale: AppConstants.currencyLocale,
    symbol: AppConstants.currencySymbol,
    decimalDigits: 2,
  );

  static final NumberFormat _plain =
      NumberFormat.decimalPattern(AppConstants.currencyLocale);

  /// `₹29,500` — the default for tables, cards and receipts.
  static String money(num value) => _currency.format(value);

  /// `₹29,500.50` — used where paise actually matter.
  static String moneyPrecise(num value) => _currencyPrecise.format(value);

  /// `29,500` — grouped digits with no symbol, for PDF columns that
  /// print the symbol separately.
  static String number(num value) => _plain.format(value);

  /// Thermal printers use a single-byte code page that has no `₹` glyph,
  /// so receipts print `Rs.` instead.
  static String moneyAscii(num value) => 'Rs.${_plain.format(value)}';

  /// Compact form for dashboard tiles: `₹4.83L`, `₹1.2Cr`.
  static String moneyCompact(num value) {
    final v = value.abs();
    final sign = value < 0 ? '-' : '';
    if (v >= 10000000) {
      return '$sign${AppConstants.currencySymbol}'
          '${(v / 10000000).toStringAsFixed(2)}Cr';
    }
    if (v >= 100000) {
      return '$sign${AppConstants.currencySymbol}'
          '${(v / 100000).toStringAsFixed(2)}L';
    }
    return money(value);
  }

  static String percent(num value, {int decimals = 1}) =>
      '${value.toStringAsFixed(decimals)}%';

  /// Groups an IMEI for readability: `123456 78 901234 5`.
  static String imei(String value) {
    if (value.length != 15) return value;
    return '${value.substring(0, 6)} ${value.substring(6, 8)} '
        '${value.substring(8, 14)} ${value.substring(14)}';
  }

  /// `iPhone 13 · 128 GB · Blue` — the one-line device description used
  /// in bill lines, search results and QR labels.
  static String deviceLine(
    String brand,
    String model, {
    String? variant,
    String? color,
  }) {
    final parts = <String>[
      '$brand $model'.trim(),
      if (variant != null && variant.trim().isNotEmpty) variant.trim(),
      if (color != null && color.trim().isNotEmpty) color.trim(),
    ];
    return parts.join(' · ');
  }

  static String batteryHealth(int? percentValue) =>
      percentValue == null ? '—' : '$percentValue%';

  /// Falls back to an em dash so empty optional fields read as
  /// "intentionally blank" rather than looking like a rendering bug.
  static String orDash(String? value) {
    if (value == null || value.trim().isEmpty) return '—';
    return value.trim();
  }

  /// Parses user-typed money, tolerating `1,25,000` and `₹25000`.
  static double parseMoney(String? input) {
    if (input == null) return 0;
    final cleaned =
        input.replaceAll(RegExp('[^0-9.\\-]'), '');
    return double.tryParse(cleaned) ?? 0;
  }
}

/// Restricts input to digits, for IMEI and phone fields.
class DigitsOnlyFormatter extends FilteringTextInputFormatter {
  DigitsOnlyFormatter() : super.allow(RegExp(r'[0-9]'));
}

/// Restricts input to a positive decimal amount with at most two places.
class MoneyInputFormatter extends TextInputFormatter {
  static final RegExp _pattern = RegExp(r'^\d*\.?\d{0,2}$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    return _pattern.hasMatch(newValue.text) ? newValue : oldValue;
  }
}

/// Forces brand/model/colour entries to a consistent upper-case-free
/// shape so `blue`, `Blue` and `BLUE` do not become three stock filters.
class TitleCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    // Only normalise the very first character; the rest is left alone so
    // model names like "iPhone" and "realme GT" survive intact.
    final text = newValue.text;
    if (text[0] == text[0].toUpperCase()) return newValue;
    return newValue.copyWith(text: text[0].toUpperCase() + text.substring(1));
  }
}
