import 'package:hive_flutter/hive_flutter.dart';

import '../../models/printer_settings.dart';
import '../../models/shop_settings.dart';
import '../../models/user.dart';
import '../../utils/constants.dart';

/// Raised when the database cannot satisfy a request.
///
/// Carries a short, user-facing [message]; screens show that and never a
/// stack trace. [cause] keeps the underlying error for debugging.
class DatabaseException implements Exception {
  final String message;
  final Object? cause;

  const DatabaseException(this.message, [this.cause]);

  @override
  String toString() => message;
}

/// Owns the Hive boxes and everything that is not entity-specific:
/// startup, migration, settings, the staff session, and the shared
/// sequence counters.
///
/// Entity CRUD lives in the four `*_database_service.dart` classes, which
/// read their boxes from here. Storage is plain JSON maps rather than
/// generated `TypeAdapter`s — that is the pattern the original billing
/// app used, it keeps `build_runner` out of the build, and it makes the
/// backup file a readable JSON document.
///
/// Everything is local. No network, no Firebase, no sync.
class HiveService {
  static final HiveService _instance = HiveService._internal();
  factory HiveService() => _instance;
  HiveService._internal();

  late Box _mobilesBox;
  late Box _billsBox;
  late Box _customersBox;
  late Box _stockTxBox;
  late Box _settingsBox;
  late Box _sessionBox;
  late Box _adminBox;

  bool _initialised = false;
  bool get isInitialised => _initialised;

  // Boxes are exposed to the sibling database services only.
  Box get mobilesBox => _requireBox(_mobilesBox);
  Box get billsBox => _requireBox(_billsBox);
  Box get customersBox => _requireBox(_customersBox);
  Box get stockTxBox => _requireBox(_stockTxBox);
  Box get settingsBox => _requireBox(_settingsBox);
  Box get sessionBox => _requireBox(_sessionBox);
  Box get adminBox => _requireBox(_adminBox);

  Box _requireBox(Box box) {
    if (!_initialised) {
      throw const DatabaseException(
        'Local database is not ready yet. Please restart the application.',
      );
    }
    return box;
  }

  /// Opens every box and runs pending migrations. Must complete before
  /// `runApp`.
  ///
  /// [storagePath] overrides where the boxes live. The app leaves it
  /// null, which puts the data in the user's documents folder via
  /// `path_provider`. Tests pass a temporary directory, because
  /// `initFlutter` depends on a plugin that does not exist outside a
  /// running app — and it would also suit a portable USB install.
  Future<void> init({String? storagePath}) async {
    if (_initialised) return;
    try {
      if (storagePath != null) {
        Hive.init(storagePath);
      } else {
        // Subdirectory rather than the bare Documents folder, so the
        // shop's data sits together in one place the owner can find and
        // copy, instead of scattering .hive files among their files.
        await Hive.initFlutter(AppConstants.storageFolderName);
      }

      _mobilesBox = await Hive.openBox(AppConstants.mobilesBox);
      _billsBox = await Hive.openBox(AppConstants.billsBox);
      _customersBox = await Hive.openBox(AppConstants.customersBox);
      _stockTxBox = await Hive.openBox(AppConstants.stockTxBox);
      _settingsBox = await Hive.openBox(AppConstants.settingsBox);
      _sessionBox = await Hive.openBox(AppConstants.sessionBox);
      _adminBox = await Hive.openBox(AppConstants.adminBox);

      _initialised = true;

      await _seedDefaultStaffUser();
      await _runMigrations();
    } catch (e) {
      throw DatabaseException(
        'Unable to open the local database. Please restart the application.',
        e,
      );
    }
  }

  Future<void> close() async {
    if (!_initialised) return;
    await Hive.close();
    _initialised = false;
  }

  // ─── Migration ──────────────────────────────────────────────

  /// Migrates storage written by earlier versions.
  ///
  /// v1 (the original billing app) kept every bill in a single list under
  /// one key: `bills_box['bills'] = [ … ]`. v2 stores one entry per bill
  /// keyed by id, so a sale writes one record instead of rewriting the
  /// whole history. The old list is converted and then left in place
  /// under a renamed key rather than deleted, so a failed migration
  /// cannot lose a shop's sales history.
  Future<void> _runMigrations() async {
    final current =
        _settingsBox.get(AppConstants.schemaVersionKey, defaultValue: 0) as int;
    if (current >= AppConstants.schemaVersion) return;

    if (current < 2) {
      await _migrateLegacyBillList();
      await _migrateLegacyCustomerList();
    }

    await _settingsBox.put(
      AppConstants.schemaVersionKey,
      AppConstants.schemaVersion,
    );
  }

  Future<void> _migrateLegacyBillList() async {
    final legacy = _billsBox.get('bills');
    if (legacy is! List || legacy.isEmpty) return;

    var migrated = 0;
    for (final raw in legacy) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = map['id'];
      if (id is! String || id.isEmpty) continue;
      if (_billsBox.containsKey(id)) continue;
      await _billsBox.put(id, map);
      migrated++;
    }

    await _billsBox.put('bills__migrated_v1_backup', legacy);
    await _billsBox.delete('bills');
    await _settingsBox.put('migration_v2_bills_migrated', migrated);
  }

  Future<void> _migrateLegacyCustomerList() async {
    final legacy = _customersBox.get('customers');
    if (legacy is! List || legacy.isEmpty) return;

    for (final raw in legacy) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = map['id'];
      if (id is! String || id.isEmpty) continue;
      if (_customersBox.containsKey(id)) continue;
      await _customersBox.put(id, map);
    }

    await _customersBox.put('customers__migrated_v1_backup', legacy);
    await _customersBox.delete('customers');
  }

  /// Rows in the entity boxes, skipping the migration backup keys.
  ///
  /// Every real record is stored under its own id, so anything whose key
  /// contains `__` is bookkeeping and must not be parsed as an entity.
  static bool isEntityKey(dynamic key) =>
      key is String && !key.contains('__');

  // ─── Sequence counters ──────────────────────────────────────

  /// Atomically allocates the next number in a named sequence.
  ///
  /// This is the single place a sequence advances. It reads, increments
  /// and writes without an `await` in between, so two concurrent callers
  /// on Dart's single-threaded event loop cannot both observe the same
  /// value — which is what guarantees no two handsets are ever handed the
  /// same internal ID.
  Future<int> nextSequence(String key) async {
    final current = _settingsBox.get(key, defaultValue: 0) as int;
    final next = current + 1;
    await _settingsBox.put(key, next);
    return next;
  }

  int peekSequence(String key) =>
      _settingsBox.get(key, defaultValue: 0) as int;

  /// Raises a sequence so it sits above an existing value.
  ///
  /// Used after a restore: the imported data may contain `MOB-000420`
  /// while the counter in the restored settings says 3, and issuing
  /// `MOB-000004` next would eventually collide.
  Future<void> raiseSequenceTo(String key, int minimum) async {
    final current = _settingsBox.get(key, defaultValue: 0) as int;
    if (minimum > current) {
      await _settingsBox.put(key, minimum);
    }
  }

  // ─── Settings ───────────────────────────────────────────────

  ShopSettings getShopSettings() {
    final raw = _settingsBox.get(AppConstants.shopSettingsKey);
    if (raw is! Map) return ShopSettings.defaults;
    return ShopSettings.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<void> saveShopSettings(ShopSettings settings) =>
      _settingsBox.put(AppConstants.shopSettingsKey, settings.toJson());

  PrinterSettings getPrinterSettings() {
    final raw = _settingsBox.get(AppConstants.printerSettingsKey);
    if (raw is! Map) return PrinterSettings.defaults;
    return PrinterSettings.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<void> savePrinterSettings(PrinterSettings settings) =>
      _settingsBox.put(AppConstants.printerSettingsKey, settings.toJson());

  bool isDarkMode() =>
      _settingsBox.get(AppConstants.themeMode, defaultValue: false) as bool;

  Future<void> setThemeMode(bool isDark) =>
      _settingsBox.put(AppConstants.themeMode, isDark);

  // ─── Staff session ──────────────────────────────────────────

  Future<void> _seedDefaultStaffUser() async {
    if (_sessionBox.get(AppConstants.registeredUsers) != null) return;
    final defaultUser = AppUser(
      email: AppConstants.defaultEmail,
      username: AppConstants.defaultUsername,
      password: AppConstants.defaultPassword,
    );
    await _sessionBox
        .put(AppConstants.registeredUsers, [defaultUser.toJson()]);
  }

  List<AppUser> getUsers() {
    final raw = _sessionBox
        .get(AppConstants.registeredUsers, defaultValue: <dynamic>[]) as List;
    return raw
        .whereType<Map>()
        .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  bool isLoggedIn() =>
      _sessionBox.get(AppConstants.isLoggedIn, defaultValue: false) as bool;

  Future<void> setLoggedIn(
    bool value, {
    String email = '',
    String name = '',
  }) async {
    await _sessionBox.put(AppConstants.isLoggedIn, value);
    if (value) {
      await _sessionBox.put(AppConstants.userEmail, email);
      await _sessionBox.put(AppConstants.userName, name);
    }
  }

  String getUserEmail() =>
      _sessionBox.get(AppConstants.userEmail, defaultValue: '') as String;

  String getUserName() =>
      _sessionBox.get(AppConstants.userName, defaultValue: '') as String;

  /// Returns the matching user, or `null` when the credentials are wrong.
  AppUser? validateLogin(String email, String password) {
    final target = email.trim().toLowerCase();
    for (final user in getUsers()) {
      if (user.email.toLowerCase() == target && user.password == password) {
        return user;
      }
    }
    return null;
  }

  /// Returns `false` when the email is already registered.
  Future<bool> registerUser(
    String email,
    String username,
    String password,
  ) async {
    final users = getUsers();
    final target = email.trim().toLowerCase();
    if (users.any((u) => u.email.toLowerCase() == target)) return false;

    users.add(
      AppUser(email: email.trim(), username: username, password: password),
    );
    await _sessionBox.put(
      AppConstants.registeredUsers,
      users.map((u) => u.toJson()).toList(),
    );
    return true;
  }

  Future<void> logout() async {
    await _sessionBox.put(AppConstants.isLoggedIn, false);
    await _sessionBox.delete(AppConstants.userEmail);
    await _sessionBox.delete(AppConstants.userName);
  }

  // ─── Backup support ─────────────────────────────────────────

  /// Every settings entry except the staff session, for the backup file.
  Map<String, dynamic> exportSettings() {
    final out = <String, dynamic>{};
    for (final key in _settingsBox.keys) {
      if (key is! String) continue;
      out[key] = _settingsBox.get(key);
    }
    return out;
  }

  Future<void> importSettings(Map<String, dynamic> settings) async {
    for (final entry in settings.entries) {
      await _settingsBox.put(entry.key, entry.value);
    }
  }

  /// Wipes business data. Used only by Restore, after the user has
  /// explicitly confirmed replacing what is on disk.
  Future<void> clearBusinessData() async {
    await _mobilesBox.clear();
    await _billsBox.clear();
    await _customersBox.clear();
    await _stockTxBox.clear();
  }
}
