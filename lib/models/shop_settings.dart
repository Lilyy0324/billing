import '../utils/constants.dart';

/// Shop identity printed on bills, receipts and PDF invoices.
///
/// Editable at runtime from Settings → Shop Settings, so the app can be
/// handed to a shop without recompiling. Defaults come from
/// [AppConstants] and are only used on first run.
class ShopSettings {
  final String shopName;
  final String address;
  final String phone;
  final String email;

  /// GSTIN / tax registration, printed under the address when set.
  final String gstin;

  /// Closing line on the receipt, e.g. "Thank you for your purchase!".
  final String billFooter;

  /// Terms printed in small type at the foot of the receipt — typically
  /// the second-hand warranty policy.
  final String billTerms;

  /// Absolute path to a logo image, used on the A4 invoice. Thermal
  /// receipts stay text-only for print speed and reliability.
  final String? logoPath;

  /// Default tax rate applied to new bills. Many second-hand shops sell
  /// under the margin scheme and leave this at zero.
  final double defaultTaxPercentage;

  const ShopSettings({
    this.shopName = AppConstants.defaultShopName,
    this.address = AppConstants.defaultShopAddress,
    this.phone = AppConstants.defaultShopPhone,
    this.email = AppConstants.defaultShopEmail,
    this.gstin = '',
    this.billFooter = AppConstants.defaultBillFooter,
    this.billTerms = '',
    this.logoPath,
    this.defaultTaxPercentage = 0.0,
  });

  static const ShopSettings defaults = ShopSettings();

  bool get hasLogo => (logoPath ?? '').trim().isNotEmpty;
  bool get hasGstin => gstin.trim().isNotEmpty;
  bool get hasEmail => email.trim().isNotEmpty;
  bool get hasTerms => billTerms.trim().isNotEmpty;

  /// Address collapsed to single-spaced lines, for the receipt header.
  List<String> get addressLines => address
      .split(RegExp(r'[\r\n,]+'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  ShopSettings copyWith({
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
      ShopSettings(
        shopName: shopName ?? this.shopName,
        address: address ?? this.address,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        gstin: gstin ?? this.gstin,
        billFooter: billFooter ?? this.billFooter,
        billTerms: billTerms ?? this.billTerms,
        logoPath: clearLogo ? null : (logoPath ?? this.logoPath),
        defaultTaxPercentage:
            defaultTaxPercentage ?? this.defaultTaxPercentage,
      );

  Map<String, dynamic> toJson() => {
        'shopName': shopName,
        'address': address,
        'phone': phone,
        'email': email,
        'gstin': gstin,
        'billFooter': billFooter,
        'billTerms': billTerms,
        'logoPath': logoPath,
        'defaultTaxPercentage': defaultTaxPercentage,
      };

  factory ShopSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return defaults;
    String s(String key, String fallback) {
      final v = json[key];
      return v is String ? v : fallback;
    }

    return ShopSettings(
      shopName: s('shopName', AppConstants.defaultShopName),
      address: s('address', AppConstants.defaultShopAddress),
      phone: s('phone', AppConstants.defaultShopPhone),
      email: s('email', AppConstants.defaultShopEmail),
      gstin: s('gstin', ''),
      billFooter: s('billFooter', AppConstants.defaultBillFooter),
      billTerms: s('billTerms', ''),
      logoPath: (json['logoPath'] as String?)?.trim().isNotEmpty == true
          ? json['logoPath'] as String
          : null,
      defaultTaxPercentage:
          (json['defaultTaxPercentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
