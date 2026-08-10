import 'package:uuid/uuid.dart';

import 'constants.dart';

/// Pure formatting/parsing for the identifiers the app issues.
///
/// This class deliberately holds **no state**: allocating the next
/// sequence number requires the database (so two mobiles can never be
/// handed the same ID) and lives in `MobileDatabaseService.reserveNextId`
/// / `BillNumberService`. Keeping the formatting separate is what makes
/// those services unit-testable.
class IdGenerator {
  IdGenerator._();

  static const Uuid _uuid = Uuid();

  /// Opaque primary key for records that are not user-facing.
  static String uuid() => _uuid.v4();

  // ─── Internal mobile ID ─────────────────────────────────────

  /// Formats a sequence number as `MOB-000127`.
  ///
  /// Numbers beyond the padding width are not truncated — a shop that
  /// somehow reaches `MOB-1000000` gets a longer ID rather than a
  /// duplicate of `MOB-000000`.
  static String formatMobileId(int sequence) {
    final digits = sequence
        .toString()
        .padLeft(AppConstants.mobileIdDigits, '0');
    return '${AppConstants.mobileIdPrefix}$digits';
  }

  /// Extracts the sequence number from `MOB-000127`, or `null` if the
  /// string is not an internal ID.
  static int? parseMobileId(String? id) {
    if (id == null) return null;
    final normalised = normaliseScan(id);
    if (!normalised.startsWith(AppConstants.mobileIdPrefix)) return null;
    return int.tryParse(
      normalised.substring(AppConstants.mobileIdPrefix.length),
    );
  }

  static bool isMobileId(String? id) => parseMobileId(id) != null;

  // ─── Bill number ────────────────────────────────────────────

  /// Formats a sequence number as `INV-000045`.
  static String formatBillNumber(int sequence) {
    final digits =
        sequence.toString().padLeft(AppConstants.billNumberDigits, '0');
    return '${AppConstants.billPrefix}$digits';
  }

  static int? parseBillNumber(String? number) {
    if (number == null) return null;
    final normalised = normaliseScan(number);
    if (!normalised.startsWith(AppConstants.billPrefix)) return null;
    return int.tryParse(
      normalised.substring(AppConstants.billPrefix.length),
    );
  }

  // ─── Scanner input ──────────────────────────────────────────

  /// Normalises raw text coming off the handheld scanner.
  ///
  /// HID scanners commonly append CR/LF and may be configured with a
  /// prefix/suffix; some also emit a leading space. Upper-casing means a
  /// sticker read as `mob-000127` still resolves.
  static String normaliseScan(String raw) =>
      raw.trim().replaceAll(RegExp(r'[\r\n\t]'), '').toUpperCase();
}
