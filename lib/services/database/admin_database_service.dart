import '../../models/admin.dart';
import '../../utils/constants.dart';
import 'hive_service.dart';

/// Storage for the local admin credential.
///
/// Deliberately thin: it reads and writes one record. All hashing,
/// verification and default-password bootstrapping is in
/// `AdminAuthService`, so the crypto lives in exactly one place.
class AdminDatabaseService {
  static final AdminDatabaseService _instance =
      AdminDatabaseService._internal();
  factory AdminDatabaseService() => _instance;
  AdminDatabaseService._internal();

  final HiveService _hive = HiveService();

  /// The stored credential, or `null` before first run has bootstrapped
  /// one.
  AdminCredential? get() {
    final raw = _hive.adminBox.get(AppConstants.adminRecordKey);
    if (raw is! Map) return null;
    try {
      return AdminCredential.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  bool get exists => get() != null;

  Future<void> save(AdminCredential credential) async {
    try {
      await _hive.adminBox
          .put(AppConstants.adminRecordKey, credential.toJson());
    } catch (e) {
      throw DatabaseException(
        'Unable to save the admin password. Please try again.',
        e,
      );
    }
  }

  // ─── Lockout ────────────────────────────────────────────────
  //
  // Wrong-password attempts are counted and the admin screen is locked
  // for a short window after a run of failures. This is stored rather
  // than held in memory so restarting the app does not clear a lockout.

  static const String _failedAttemptsKey = 'failed_attempts';
  static const String _lockedUntilKey = 'locked_until';

  int get failedAttempts =>
      _hive.adminBox.get(_failedAttemptsKey, defaultValue: 0) as int;

  DateTime? get lockedUntil {
    final raw = _hive.adminBox.get(_lockedUntilKey);
    return raw is String ? DateTime.tryParse(raw) : null;
  }

  bool get isLockedOut {
    final until = lockedUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  Duration get lockoutRemaining {
    final until = lockedUntil;
    if (until == null) return Duration.zero;
    final remaining = until.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Future<void> recordFailedAttempt({
    int maxAttempts = 5,
    Duration lockout = const Duration(minutes: 2),
  }) async {
    final attempts = failedAttempts + 1;
    await _hive.adminBox.put(_failedAttemptsKey, attempts);
    if (attempts >= maxAttempts) {
      await _hive.adminBox.put(
        _lockedUntilKey,
        DateTime.now().add(lockout).toIso8601String(),
      );
      await _hive.adminBox.put(_failedAttemptsKey, 0);
    }
  }

  Future<void> clearFailedAttempts() async {
    await _hive.adminBox.put(_failedAttemptsKey, 0);
    await _hive.adminBox.delete(_lockedUntilKey);
  }
}
