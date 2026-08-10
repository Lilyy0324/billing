/// Application-wide constants.
///
/// Shop details live in [ShopSettings] (editable at runtime from
/// Settings → Shop Settings); the values here are only the factory
/// defaults used the first time the app starts.
class AppConstants {
  AppConstants._();

  static const String appName = 'Mobile Shop Manager';
  static const String appTagline = 'Second-Hand Mobile Inventory & Billing';
  static const String appVersion = '1.0.0';
  static const String developer = 'Synclify Solutions';

  /// Folder under the user's Documents directory holding the database.
  static const String storageFolderName = 'MobileShopManager';

  // ─── Hive box names ─────────────────────────────────────────
  static const String mobilesBox = 'mobiles_box';
  static const String billsBox = 'bills_box';
  static const String customersBox = 'customers_box';
  static const String stockTxBox = 'stock_tx_box';
  static const String settingsBox = 'settings_box';
  static const String sessionBox = 'session_box';
  static const String adminBox = 'admin_box';

  /// Legacy box from the original billing app. Opened once on startup so
  /// existing product/bill data can be migrated, then left alone.
  static const String legacyProductsBox = 'products_box';

  // ─── Session keys ───────────────────────────────────────────
  static const String isLoggedIn = 'is_logged_in';
  static const String userEmail = 'user_email';
  static const String userName = 'user_name';
  static const String registeredUsers = 'registered_users';

  // ─── Settings keys ──────────────────────────────────────────
  static const String themeMode = 'theme_mode';
  static const String shopSettingsKey = 'shop_settings';
  static const String printerSettingsKey = 'printer_settings';
  static const String mobileSequenceKey = 'mobile_sequence';
  static const String billSequenceKey = 'bill_sequence';
  static const String schemaVersionKey = 'schema_version';

  // ─── Admin keys ─────────────────────────────────────────────
  static const String adminRecordKey = 'admin_record';

  /// Current storage schema version, used to run one-time migrations.
  static const int schemaVersion = 2;

  // ─── Staff login defaults (seeded on first run only) ────────
  static const String defaultEmail = 'staff@shop.local';
  static const String defaultUsername = 'Staff';
  static const String defaultPassword = 'staff123';

  // ─── Identifiers ────────────────────────────────────────────
  /// Prefix for the auto-generated internal mobile ID, e.g. `MOB-000127`.
  static const String mobileIdPrefix = 'MOB-';
  static const int mobileIdDigits = 6;

  /// Prefix for bill numbers, e.g. `INV-000045`.
  static const String billPrefix = 'INV-';
  static const int billNumberDigits = 6;

  // ─── Currency ───────────────────────────────────────────────
  static const String currencySymbol = '₹'; // ₹
  static const String currencyLocale = 'en_IN';

  // ─── Layout ─────────────────────────────────────────────────
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;
  static const double borderRadius = 10.0;
  static const double sidebarWidth = 236.0;
  static const double sidebarCollapsedWidth = 68.0;
  static const double contentMaxWidth = 1600.0;

  // ─── Printing defaults ──────────────────────────────────────
  /// Thermal receipt paper width in millimetres (3-inch roll).
  static const double thermalWidthMm = 80.0;

  /// Default QR sticker size in millimetres. Adjustable in
  /// Settings → Printer Settings to match the loaded label roll.
  static const double qrLabelWidthMm = 40.0;
  static const double qrLabelHeightMm = 30.0;

  // ─── Scanner ────────────────────────────────────────────────
  /// A handheld HID scanner types far faster than a human. Keystrokes
  /// arriving closer together than this are treated as one scan.
  static const Duration scannerKeyGap = Duration(milliseconds: 120);

  /// Shortest string accepted as a scan (guards against stray keys).
  static const int scannerMinLength = 4;

  // ─── Shop defaults ──────────────────────────────────────────
  static const String defaultShopName = 'Second-Hand Mobile Shop';
  static const String defaultShopAddress = 'Shop address line 1, City';
  static const String defaultShopPhone = '+91 00000 00000';
  static const String defaultShopEmail = '';
  static const String defaultBillFooter = 'Thank you for your purchase!';

  // ─── Business rules ─────────────────────────────────────────
  /// Valid IMEI lengths. 15 is the standard; 16 and 17 cover IMEISV and
  /// some older/CDMA devices that shops still take in.
  static const List<int> validImeiLengths = [15, 16, 17];

  /// Accessory checkboxes offered on the Add/Edit Mobile form.
  static const List<String> accessoryOptions = [
    'Original Box',
    'Charger',
    'Cable',
    'Adapter',
    'Earphones',
    'Original Bill',
    'Warranty Card',
  ];

  /// Suggested values for the optional per-part condition fields.
  static const List<String> conditionGrades = [
    'Excellent',
    'Good',
    'Average',
    'Poor',
    'Not Working',
  ];

  static const List<String> paymentMethods = [
    'Cash',
    'UPI',
    'Card',
    'Bank Transfer',
    'EMI',
    'Exchange',
  ];
}
