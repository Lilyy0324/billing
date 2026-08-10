import 'package:flutter/material.dart';

import '../models/shop_settings.dart';
import '../services/database/hive_service.dart';

/// Shop identity and appearance settings.
///
/// Also owns the theme mode, which used to live in its own provider —
/// both are "application preferences read from the settings box", and
/// keeping them together means one listener instead of two.
class SettingsProvider extends ChangeNotifier {
  final HiveService _hive = HiveService();

  ShopSettings _shop = ShopSettings.defaults;
  ThemeMode _themeMode = ThemeMode.light;
  bool _loaded = false;

  ShopSettings get shop => _shop;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get isLoaded => _loaded;

  /// True while the shop is still running on the placeholder details, so
  /// Settings can prompt the owner to fill them in before printing bills
  /// with a fake address on them.
  bool get needsShopSetup =>
      _shop.shopName == ShopSettings.defaults.shopName ||
      _shop.address == ShopSettings.defaults.address;

  Future<void> load() async {
    _shop = _hive.getShopSettings();
    _themeMode = _hive.isDarkMode() ? ThemeMode.dark : ThemeMode.light;
    _loaded = true;
    notifyListeners();
  }

  Future<void> saveShop(ShopSettings settings) async {
    await _hive.saveShopSettings(settings);
    _shop = settings;
    notifyListeners();
  }

  Future<void> updateShop({
    String? shopName,
    String? address,
    String? phone,
    String? email,
    String? gstin,
    String? billFooter,
    String? billTerms,
    String? logoPath,
    bool clearLogo = false,
    double? defaultTaxPercentage,
  }) =>
      saveShop(
        _shop.copyWith(
          shopName: shopName,
          address: address,
          phone: phone,
          email: email,
          gstin: gstin,
          billFooter: billFooter,
          billTerms: billTerms,
          logoPath: logoPath,
          clearLogo: clearLogo,
          defaultTaxPercentage: defaultTaxPercentage,
        ),
      );

  Future<void> toggleTheme() =>
      setThemeMode(isDarkMode ? ThemeMode.light : ThemeMode.dark);

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _hive.setThemeMode(mode == ThemeMode.dark);
    notifyListeners();
  }

  /// Re-reads from disk. Used after a restore, which rewrites settings
  /// underneath the running app.
  Future<void> reload() => load();
}
