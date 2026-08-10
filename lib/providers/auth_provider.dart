import 'package:flutter/material.dart';

import '../services/database/hive_service.dart';
import '../utils/validators.dart';

/// Staff sign-in state.
///
/// This is the *operational* login — who is standing at the counter. It
/// deliberately grants no access to financial data; profit, purchase cost
/// and stock valuation sit behind [AdminProvider] and a separate
/// password, so a staff account can never reveal them.
class AuthProvider extends ChangeNotifier {
  final HiveService _hive = HiveService();

  bool _isLoggedIn = false;
  String _userName = '';
  String _userEmail = '';

  bool get isLoggedIn => _isLoggedIn;
  String get userName => _userName;
  String get userEmail => _userEmail;

  /// First name only, for the dashboard greeting.
  String get displayName {
    final trimmed = _userName.trim();
    if (trimmed.isEmpty) return 'there';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get initial =>
      _userName.trim().isEmpty ? '?' : _userName.trim()[0].toUpperCase();

  /// Restores a previous session, if the user did not log out.
  Future<void> checkSession() async {
    _isLoggedIn = _hive.isLoggedIn();
    _userName = _hive.getUserName();
    _userEmail = _hive.getUserEmail();
    notifyListeners();
  }

  // Validators are exposed here so login and register forms share the
  // same rules as the rest of the app.
  String? validateName(String? value) => Validators.name(value);
  String? validateEmail(String? value) =>
      Validators.email(value, isRequired: true);
  String? validatePassword(String? value) => Validators.password(value);
  String? validateConfirmPassword(String? password, String? confirm) =>
      Validators.confirmPassword(password, confirm);

  /// Returns `null` on success, or a message to show.
  Future<String?> login(String email, String password) async {
    final user = _hive.validateLogin(email.trim(), password);
    if (user == null) {
      return 'Incorrect email or password.';
    }

    _isLoggedIn = true;
    _userEmail = user.email;
    _userName = user.username;
    await _hive.setLoggedIn(true, email: user.email, name: user.username);
    notifyListeners();
    return null;
  }

  /// Returns `null` on success, or a message to show.
  Future<String?> register(
    String email,
    String username,
    String password,
  ) async {
    final created =
        await _hive.registerUser(email.trim(), username.trim(), password);
    if (!created) {
      return 'An account with this email already exists.';
    }
    return null;
  }

  Future<void> logout() async {
    await _hive.logout();
    _isLoggedIn = false;
    _userName = '';
    _userEmail = '';
    notifyListeners();
  }
}
