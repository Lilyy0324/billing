import 'mobile.dart';

/// One handset on a bill.
///
/// Quantity is always 1 by construction: a second-hand phone is a unique
/// physical object, so "2 × iPhone 13" is two bill lines pointing at two
/// different internal IDs. That is the whole reason this is not the old
/// product-with-quantity line item.
///
/// The device details are **copied** onto the line rather than looked up
/// through [mobileInternalId]. A bill is a historical record: if the
/// handset is later edited, or a returned device is re-listed at a new
/// price, the original bill must still print exactly what the customer
/// bought.
class BillItem {
  final String mobileInternalId;
  final String brand;
  final String model;
  final String variant;
  final String color;
  final String imei1;
  final String? imei2;

  /// Listed price at the time of sale.
  final double price;

  /// Discount applied to this specific handset.
  double lineDiscount;

  /// Cost of the handset at the time of sale.
  ///
  /// Stored so profit reports stay correct even after the mobile record
  /// changes, but **never** rendered on a customer-facing bill or
  /// receipt — it is read only through the admin-protected reports.
  final double purchasePrice;

  BillItem({
    required this.mobileInternalId,
    required this.brand,
    required this.model,
    required this.variant,
    required this.color,
    required this.imei1,
    required this.price,
    this.imei2,
    this.lineDiscount = 0.0,
    this.purchasePrice = 0.0,
  });

  /// Snapshots a handset onto a new bill line.
  factory BillItem.fromMobile(Mobile mobile, {double lineDiscount = 0.0}) =>
      BillItem(
        mobileInternalId: mobile.internalId,
        brand: mobile.brand,
        model: mobile.model,
        variant: mobile.variant,
        color: mobile.color,
        imei1: mobile.imei1,
        imei2: mobile.imei2,
        price: mobile.sellingPrice,
        lineDiscount: lineDiscount,
        purchasePrice: mobile.purchasePrice,
      );

  /// Amount the customer pays for this line.
  double get total => (price - lineDiscount).clamp(0, double.infinity);

  /// Admin-only margin on this line.
  double get profit => total - purchasePrice;

  /// `iPhone 13 · 128 GB · Blue`
  String get displayName {
    final parts = <String>[
      '$brand $model'.trim(),
      if (variant.trim().isNotEmpty) variant.trim(),
      if (color.trim().isNotEmpty) color.trim(),
    ];
    return parts.join(' · ');
  }

  String get shortName => '$brand $model'.trim();

  BillItem copyWith({double? lineDiscount}) => BillItem(
        mobileInternalId: mobileInternalId,
        brand: brand,
        model: model,
        variant: variant,
        color: color,
        imei1: imei1,
        imei2: imei2,
        price: price,
        lineDiscount: lineDiscount ?? this.lineDiscount,
        purchasePrice: purchasePrice,
      );

  Map<String, dynamic> toJson() => {
        'mobileInternalId': mobileInternalId,
        'brand': brand,
        'model': model,
        'variant': variant,
        'color': color,
        'imei1': imei1,
        'imei2': imei2,
        'price': price,
        'lineDiscount': lineDiscount,
        'purchasePrice': purchasePrice,
      };

  factory BillItem.fromJson(Map<String, dynamic> json) => BillItem(
        // `productId`/`productName` are the legacy field names from the
        // original billing app; read them so old bills still open.
        mobileInternalId: (json['mobileInternalId'] ??
            json['productId'] ??
            '') as String,
        brand: json['brand'] as String? ?? '',
        model: (json['model'] ?? json['productName'] ?? '') as String,
        variant: json['variant'] as String? ?? '',
        color: json['color'] as String? ?? '',
        imei1: json['imei1'] as String? ?? '',
        imei2: json['imei2'] as String?,
        price: (json['price'] as num?)?.toDouble() ?? 0.0,
        lineDiscount: (json['lineDiscount'] as num?)?.toDouble() ?? 0.0,
        purchasePrice: (json['purchasePrice'] as num?)?.toDouble() ?? 0.0,
      );

  @override
  String toString() => '$mobileInternalId — $displayName';
}
