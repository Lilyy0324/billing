import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../models/admin.dart';
import '../database/admin_database_service.dart';

/// Outcome of an admin sign-in attempt.
enum AdminAuthResult {
  success,
  wrongPassword,
  lockedOut,
  notConfigured;

  bool get isSuccess => this == AdminAuthResult.success;
}

/// Local authentication for the admin (financial) area.
///
/// Design constraints this satisfies:
///
///  * **No hard-coded password in UI code.** The credential lives in the
///    local database. On first run a random one is generated and shown
///    to the shopkeeper once, so there is no published default to guess.
///  * **No plaintext on disk.** Only a PBKDF2-HMAC-SHA256 digest and a
///    per-credential random salt are stored.
///  * **Offline.** No server, no account, no recovery email — appropriate
///    for a shop terminal that may never see the internet.
///
/// This is protection against a curious member of staff clicking into the
/// profit screen, which is the actual threat here. It is not protection
/// against someone with physical access to the machine and a hex editor,
/// and it does not pretend to be.
class AdminAuthService {
  static final AdminAuthService _instance = AdminAuthService._internal();
  factory AdminAuthService() => _instance;
  AdminAuthService._internal();

  final AdminDatabaseService _db = AdminDatabaseService();
  final Random _random = Random.secure();

  /// PBKDF2 work factor. High enough to make guessing a short password
  /// slow, low enough that unlocking the admin screen feels instant.
  static const int _iterations = 12000;
  static const int _saltBytes = 16;
  static const int _keyBytes = 32;

  static const int minPasswordLength = 6;

  bool get isConfigured => _db.exists;

  /// True while the credential is still the auto-generated one.
  bool get isUsingDefaultPassword => _db.get()?.isDefault ?? false;

  bool get isLockedOut => _db.isLockedOut;
  Duration get lockoutRemaining => _db.lockoutRemaining;

  /// Creates the credential on first run and returns the generated
  /// password in plaintext — the only time it exists outside the user's
  /// head.
  ///
  /// Returns `null` if a credential already exists, so calling this on
  /// every start is safe and can never reset a shopkeeper's password.
  Future<String?> bootstrapIfNeeded() async {
    if (_db.exists) return null;

    final generated = _generatePassword();
    await _store(generated, isDefault: true);
    return generated;
  }

  /// Verifies [password] against the stored credential.
  ///
  /// Repeated failures trigger a timed lockout, recorded in the database
  /// so restarting the app does not clear it.
  Future<AdminAuthResult> authenticate(String password) async {
    if (_db.isLockedOut) return AdminAuthResult.lockedOut;

    final credential = _db.get();
    if (credential == null) return AdminAuthResult.notConfigured;

    final candidate = _derive(
      password,
      _hexToBytes(credential.salt),
      credential.iterations,
    );

    if (_constantTimeEquals(candidate, credential.passwordHash)) {
      await _db.clearFailedAttempts();
      return AdminAuthResult.success;
    }

    await _db.recordFailedAttempt();
    return _db.isLockedOut
        ? AdminAuthResult.lockedOut
        : AdminAuthResult.wrongPassword;
  }

  /// Changes the admin password.
  ///
  /// Returns `null` on success, or a message to show the user. The
  /// current password is required so someone who wanders up to an
  /// unlocked terminal cannot lock the owner out of their own books.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final verified = await authenticate(currentPassword);
    switch (verified) {
      case AdminAuthResult.lockedOut:
        return 'Too many failed attempts. Try again in '
            '${lockoutRemaining.inSeconds} seconds.';
      case AdminAuthResult.wrongPassword:
        return 'The current password is incorrect.';
      case AdminAuthResult.notConfigured:
        return 'No admin password is configured.';
      case AdminAuthResult.success:
        break;
    }

    if (newPassword.length < minPasswordLength) {
      return 'The new password must be at least '
          '$minPasswordLength characters.';
    }
    if (newPassword == currentPassword) {
      return 'The new password must be different from the current one.';
    }

    await _store(newPassword, isDefault: false);
    await _db.clearFailedAttempts();
    return null;
  }

  /// Number of failed attempts left before a lockout.
  int get attemptsRemaining => (5 - _db.failedAttempts).clamp(0, 5);

  // ─── Internals ──────────────────────────────────────────────

  Future<void> _store(String password, {required bool isDefault}) async {
    final salt = _randomBytes(_saltBytes);
    final hash = _derive(password, salt, _iterations);

    await _db.save(
      AdminCredential(
        passwordHash: hash,
        salt: _bytesToHex(salt),
        iterations: _iterations,
        updatedAt: DateTime.now(),
        isDefault: isDefault,
      ),
    );
  }

  /// PBKDF2-HMAC-SHA256.
  ///
  /// Implemented directly rather than pulled from another package —
  /// `crypto` already provides HMAC-SHA256 and PBKDF2 on top of it is
  /// a short, well-specified loop (RFC 8018 §5.2).
  String _derive(String password, Uint8List salt, int iterations) {
    final hmac = Hmac(sha256, utf8.encode(password));
    final output = Uint8List(_keyBytes);
    final blocks = (_keyBytes / 32).ceil();
    var offset = 0;

    for (var block = 1; block <= blocks; block++) {
      // U1 = HMAC(password, salt || INT_32_BE(block))
      final blockIndex = Uint8List(4)
        ..[0] = (block >> 24) & 0xff
        ..[1] = (block >> 16) & 0xff
        ..[2] = (block >> 8) & 0xff
        ..[3] = block & 0xff;

      var u = Uint8List.fromList(
        hmac.convert(<int>[...salt, ...blockIndex]).bytes,
      );
      final accumulator = Uint8List.fromList(u);

      // Ui = HMAC(password, Ui-1), XOR-folded into the accumulator.
      for (var i = 1; i < iterations; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (var j = 0; j < accumulator.length; j++) {
          accumulator[j] ^= u[j];
        }
      }

      final take = (_keyBytes - offset).clamp(0, accumulator.length);
      output.setRange(offset, offset + take, accumulator);
      offset += take;
    }

    return _bytesToHex(output);
  }

  Uint8List _randomBytes(int length) => Uint8List.fromList(
        List<int>.generate(length, (_) => _random.nextInt(256)),
      );

  /// A readable but unguessable first-run password, e.g. `admin-7F3K92`.
  ///
  /// Ambiguous characters (O/0, I/1) are excluded so it can be written
  /// down from the screen without transcription errors.
  String _generatePassword() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final suffix = List<String>.generate(
      6,
      (_) => alphabet[_random.nextInt(alphabet.length)],
    ).join();
    return 'admin-$suffix';
  }

  /// Compares digests without an early exit, so how long the comparison
  /// takes reveals nothing about how much of the hash matched.
  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return difference == 0;
  }

  static String _bytesToHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List _hexToBytes(String hex) {
    final result = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < result.length; i++) {
      result[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return result;
  }
}
