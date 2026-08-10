import 'constants.dart';

/// Form validators. Every method returns `null` when the value is
/// acceptable and a short, user-facing message otherwise — the shape
/// Flutter's `TextFormField.validator` expects.
///
/// Uniqueness checks (duplicate IMEI, duplicate internal ID) are *not*
/// here: they need database access and live in
/// `MobileDatabaseService`. These are pure, synchronous format checks.
class Validators {
  Validators._();

  static final RegExp _digitsOnly = RegExp(r'^\d+$');
  static final RegExp _email =
      RegExp(r'^[\w.+-]+@([\w-]+\.)+[A-Za-z]{2,}$');

  // ─── Generic ────────────────────────────────────────────────

  static String? required(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) return '$fieldName is required';
    return null;
  }

  /// Optional field: only validated when the user typed something.
  static String? optional(String? value, String? Function(String) check) {
    if (value == null || value.trim().isEmpty) return null;
    return check(value.trim());
  }

  // ─── IMEI ───────────────────────────────────────────────────

  /// IMEI 1 is mandatory for every mobile.
  static String? imei1(String? value) {
    if (value == null || value.trim().isEmpty) return 'IMEI 1 is required';
    return _imeiFormat(value.trim());
  }

  /// IMEI 2 is optional; only dual-SIM devices have one.
  static String? imei2(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return _imeiFormat(value.trim());
  }

  static String? _imeiFormat(String value) {
    if (!_digitsOnly.hasMatch(value)) return 'IMEI must contain digits only';
    if (!AppConstants.validImeiLengths.contains(value.length)) {
      final lengths = AppConstants.validImeiLengths.join('/');
      return 'IMEI must be $lengths digits (entered ${value.length})';
    }
    return null;
  }

  /// Luhn check digit validation.
  ///
  /// Advisory only — the UI surfaces this as a warning rather than a hard
  /// error, because refurbished and grey-market handsets in circulation
  /// do sometimes carry IMEIs that fail Luhn, and refusing to stock a
  /// phone the shop physically has is worse than flagging it.
  static bool passesLuhn(String imei) {
    if (imei.length != 15 || !_digitsOnly.hasMatch(imei)) return false;
    var sum = 0;
    for (var i = 0; i < 15; i++) {
      var digit = int.parse(imei[14 - i]);
      if (i.isOdd) {
        digit *= 2;
        if (digit > 9) digit -= 9;
      }
      sum += digit;
    }
    return sum % 10 == 0;
  }

  // ─── Prices ─────────────────────────────────────────────────

  static String? price(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) return '$fieldName is required';
    final parsed = double.tryParse(value.trim().replaceAll(',', ''));
    if (parsed == null) return 'Enter a valid amount';
    if (parsed < 0) return '$fieldName cannot be negative';
    if (parsed > 100000000) return 'Amount looks too large';
    return null;
  }

  static String? optionalPrice(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) return null;
    return price(value, fieldName);
  }

  // ─── Battery health ─────────────────────────────────────────

  static String? batteryHealth(String? value) {
    if (value == null || value.trim().isEmpty) return null; // optional
    final cleaned = value.trim().replaceAll('%', '');
    final parsed = int.tryParse(cleaned);
    if (parsed == null) return 'Enter a whole number, e.g. 89';
    if (parsed < 0 || parsed > 100) return 'Must be between 0 and 100';
    return null;
  }

  // ─── Contact ────────────────────────────────────────────────

  static String? phone(String? value, {bool isRequired = false}) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return isRequired ? 'Phone number is required' : null;
    final digits = v.replaceAll(RegExp(r'[\s\-()+]'), '');
    if (!_digitsOnly.hasMatch(digits)) {
      return 'Phone number must contain digits only';
    }
    if (digits.length < 10 || digits.length > 15) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  static String? email(String? value, {bool isRequired = false}) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return isRequired ? 'Email is required' : null;
    if (!_email.hasMatch(v)) return 'Enter a valid email address';
    return null;
  }

  // ─── Auth ───────────────────────────────────────────────────

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Name is required';
    if (v.length < 2) return 'Name must be at least 2 characters';
    return null;
  }

  static String? password(String? value, {int minLength = 6}) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (v.length < minLength) {
      return 'Password must be at least $minLength characters';
    }
    return null;
  }

  static String? confirmPassword(String? password, String? confirm) {
    if (confirm == null || confirm.isEmpty) {
      return 'Please confirm your password';
    }
    if (password != confirm) return 'Passwords do not match';
    return null;
  }

  // ─── Discount ───────────────────────────────────────────────

  /// A discount must not exceed the amount being discounted.
  static String? discount(String? value, double maxAmount) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = double.tryParse(value.trim().replaceAll(',', ''));
    if (parsed == null) return 'Enter a valid amount';
    if (parsed < 0) return 'Discount cannot be negative';
    if (parsed > maxAmount) return 'Discount cannot exceed the subtotal';
    return null;
  }

  static String? percentage(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = double.tryParse(value.trim());
    if (parsed == null) return 'Enter a valid percentage';
    if (parsed < 0 || parsed > 100) return 'Must be between 0 and 100';
    return null;
  }
}
