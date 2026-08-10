/// The local admin credential.
///
/// Only a salted hash is ever stored — the plaintext password is not
/// written to disk anywhere, and there is no hard-coded password
/// constant in the UI. Hashing and verification live in
/// `AdminAuthService`; this model is just the stored record.
class AdminCredential {
  /// Hex-encoded PBKDF2-HMAC-SHA256 output.
  final String passwordHash;

  /// Hex-encoded random salt, unique per credential.
  final String salt;

  /// Iteration count, stored alongside the hash so the work factor can
  /// be raised later without invalidating existing credentials.
  final int iterations;

  final DateTime updatedAt;

  /// True while the credential is still the one generated on first run.
  /// The admin screens use this to nag the shopkeeper into setting a
  /// real password.
  final bool isDefault;

  const AdminCredential({
    required this.passwordHash,
    required this.salt,
    required this.iterations,
    required this.updatedAt,
    this.isDefault = false,
  });

  AdminCredential copyWith({
    String? passwordHash,
    String? salt,
    int? iterations,
    DateTime? updatedAt,
    bool? isDefault,
  }) =>
      AdminCredential(
        passwordHash: passwordHash ?? this.passwordHash,
        salt: salt ?? this.salt,
        iterations: iterations ?? this.iterations,
        updatedAt: updatedAt ?? this.updatedAt,
        isDefault: isDefault ?? this.isDefault,
      );

  Map<String, dynamic> toJson() => {
        'passwordHash': passwordHash,
        'salt': salt,
        'iterations': iterations,
        'updatedAt': updatedAt.toIso8601String(),
        'isDefault': isDefault,
      };

  factory AdminCredential.fromJson(Map<String, dynamic> json) =>
      AdminCredential(
        passwordHash: json['passwordHash'] as String? ?? '',
        salt: json['salt'] as String? ?? '',
        iterations: (json['iterations'] as num?)?.toInt() ?? 1,
        updatedAt:
            DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
                DateTime.now(),
        isDefault: json['isDefault'] as bool? ?? false,
      );
}
