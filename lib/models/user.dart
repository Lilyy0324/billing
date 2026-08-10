/// A staff login for the shop terminal.
///
/// This is the *operational* login (who is at the counter) and is
/// separate from the admin credential in [AdminCredential], which gates
/// the financial screens. Staff accounts intentionally never see profit,
/// purchase cost or stock valuation.
class AppUser {
  final String email;
  final String username;
  final String password;
  final DateTime createdAt;

  AppUser({
    required this.email,
    required this.username,
    required this.password,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  AppUser copyWith({String? username, String? password}) => AppUser(
        email: email,
        username: username ?? this.username,
        password: password ?? this.password,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'email': email,
        'username': username,
        'password': password,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        email: json['email'] as String? ?? '',
        username: json['username'] as String? ?? '',
        password: json['password'] as String? ?? '',
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
                DateTime.now(),
      );

  @override
  String toString() => '$username <$email>';
}
