import '../utils/constants.dart';

/// Lifecycle state of one physical handset.
enum MobileStatus {
  inStock,
  reserved,
  sold,
  returned,
  service;

  static MobileStatus fromJson(String? raw) => MobileStatus.values.firstWhere(
        (s) => s.name == raw,
        orElse: () => MobileStatus.inStock,
      );

  String get label => switch (this) {
        MobileStatus.inStock => 'IN STOCK',
        MobileStatus.reserved => 'RESERVED',
        MobileStatus.sold => 'SOLD',
        MobileStatus.returned => 'RETURNED',
        MobileStatus.service => 'SERVICE',
      };

  /// Whether a handset in this state may be added to a bill.
  ///
  /// `reserved` is intentionally sellable: a reservation is a hold for a
  /// specific customer, and the person at the counter is usually that
  /// customer. Billing warns before proceeding rather than blocking.
  bool get isSellable =>
      this == MobileStatus.inStock ||
      this == MobileStatus.reserved ||
      this == MobileStatus.returned;

  /// Counts towards on-hand stock and stock valuation.
  bool get isOnHand => this != MobileStatus.sold;
}

/// Optional per-part condition assessment.
///
/// Every field is nullable. A shop that does not grade parts simply
/// leaves the whole object empty, and [isEmpty] keeps it out of the UI
/// and out of the stored JSON.
class MobileCondition {
  final String? overall;
  final String? display;
  final String? body;
  final String? backPanel;
  final String? camera;
  final String? speaker;
  final String? microphone;
  final String? chargingPort;
  final String? buttons;
  final String? biometrics;
  final String? network;
  final String? wireless;

  const MobileCondition({
    this.overall,
    this.display,
    this.body,
    this.backPanel,
    this.camera,
    this.speaker,
    this.microphone,
    this.chargingPort,
    this.buttons,
    this.biometrics,
    this.network,
    this.wireless,
  });

  static const MobileCondition empty = MobileCondition();

  /// Field label → value, skipping anything the user left blank. Drives
  /// both the details screen and the condition section of the form.
  Map<String, String> get filled => {
        if (_has(overall)) 'Overall': overall!,
        if (_has(display)) 'Display': display!,
        if (_has(body)) 'Body / Frame': body!,
        if (_has(backPanel)) 'Back Panel': backPanel!,
        if (_has(camera)) 'Camera': camera!,
        if (_has(speaker)) 'Speaker': speaker!,
        if (_has(microphone)) 'Microphone': microphone!,
        if (_has(chargingPort)) 'Charging Port': chargingPort!,
        if (_has(buttons)) 'Buttons': buttons!,
        if (_has(biometrics)) 'Face / Touch ID': biometrics!,
        if (_has(network)) 'Network / SIM': network!,
        if (_has(wireless)) 'Wi-Fi / Bluetooth': wireless!,
      };

  bool get isEmpty => filled.isEmpty;
  bool get isNotEmpty => !isEmpty;

  static bool _has(String? v) => v != null && v.trim().isNotEmpty;

  MobileCondition copyWith({
    String? overall,
    String? display,
    String? body,
    String? backPanel,
    String? camera,
    String? speaker,
    String? microphone,
    String? chargingPort,
    String? buttons,
    String? biometrics,
    String? network,
    String? wireless,
  }) =>
      MobileCondition(
        overall: overall ?? this.overall,
        display: display ?? this.display,
        body: body ?? this.body,
        backPanel: backPanel ?? this.backPanel,
        camera: camera ?? this.camera,
        speaker: speaker ?? this.speaker,
        microphone: microphone ?? this.microphone,
        chargingPort: chargingPort ?? this.chargingPort,
        buttons: buttons ?? this.buttons,
        biometrics: biometrics ?? this.biometrics,
        network: network ?? this.network,
        wireless: wireless ?? this.wireless,
      );

  Map<String, dynamic> toJson() => {
        if (_has(overall)) 'overall': overall,
        if (_has(display)) 'display': display,
        if (_has(body)) 'body': body,
        if (_has(backPanel)) 'backPanel': backPanel,
        if (_has(camera)) 'camera': camera,
        if (_has(speaker)) 'speaker': speaker,
        if (_has(microphone)) 'microphone': microphone,
        if (_has(chargingPort)) 'chargingPort': chargingPort,
        if (_has(buttons)) 'buttons': buttons,
        if (_has(biometrics)) 'biometrics': biometrics,
        if (_has(network)) 'network': network,
        if (_has(wireless)) 'wireless': wireless,
      };

  factory MobileCondition.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return empty;
    String? s(String key) {
      final v = json[key];
      return v is String && v.trim().isNotEmpty ? v : null;
    }

    return MobileCondition(
      overall: s('overall'),
      display: s('display'),
      body: s('body'),
      backPanel: s('backPanel'),
      camera: s('camera'),
      speaker: s('speaker'),
      microphone: s('microphone'),
      chargingPort: s('chargingPort'),
      buttons: s('buttons'),
      biometrics: s('biometrics'),
      network: s('network'),
      wireless: s('wireless'),
    );
  }
}

/// One physical second-hand handset.
///
/// This is deliberately **not** a product with a quantity: five iPhone
/// 13s in the shop are five `Mobile` records with five internal IDs, five
/// IMEIs and five independent prices, batteries and conditions. Selling
/// one marks that exact record sold.
///
/// [internalId] is the primary key, is generated by the application and
/// is never typed by a user. It is also the QR payload printed on the
/// sticker attached to the handset.
class Mobile {
  // ─── Identity ───────────────────────────────────────────────
  final String internalId;
  String imei1;
  String? imei2;

  // ─── Device (required) ──────────────────────────────────────
  String brand;
  String model;
  String variant;
  String color;

  // ─── Device (optional) ──────────────────────────────────────
  String? ram;
  int? batteryHealth;
  MobileCondition condition;
  List<String> accessories;
  String? accessoriesNote;
  String? serialNumber;
  String? warranty;
  String? sellerSource;
  String? notes;
  String? imagePath;

  // ─── Commercials ────────────────────────────────────────────
  double purchasePrice;
  double sellingPrice;
  DateTime purchaseDate;
  DateTime? soldDate;

  /// Price the handset actually sold for, after any bill-level discount.
  /// Null until sold. Realised profit uses this, not [sellingPrice].
  double? soldPrice;

  /// Bill that sold this handset, for the audit trail.
  String? billNumber;

  // ─── State ──────────────────────────────────────────────────
  MobileStatus status;
  String? reservedFor;
  final DateTime createdAt;
  DateTime updatedAt;

  Mobile({
    required this.internalId,
    required this.imei1,
    required this.brand,
    required this.model,
    required this.variant,
    required this.color,
    required this.purchasePrice,
    required this.sellingPrice,
    DateTime? purchaseDate,
    this.imei2,
    this.ram,
    this.batteryHealth,
    this.condition = MobileCondition.empty,
    List<String>? accessories,
    this.accessoriesNote,
    this.serialNumber,
    this.warranty,
    this.sellerSource,
    this.notes,
    this.imagePath,
    this.soldDate,
    this.soldPrice,
    this.billNumber,
    this.status = MobileStatus.inStock,
    this.reservedFor,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : accessories = accessories ?? <String>[],
        purchaseDate = purchaseDate ?? DateTime.now(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  // ─── Derived ────────────────────────────────────────────────

  /// Expected margin at the listed selling price. Admin-only figure —
  /// never rendered on a customer-facing bill.
  double get expectedProfit => sellingPrice - purchasePrice;

  /// Margin actually banked. Zero until the handset is sold, because an
  /// unsold phone has earned nothing.
  double get realisedProfit =>
      status == MobileStatus.sold ? (soldPrice ?? sellingPrice) - purchasePrice : 0;

  /// Margin as a percentage of cost. Guards the divide-by-zero case of a
  /// handset acquired at no cost (e.g. an exchange write-off).
  double get expectedMarginPercent =>
      purchasePrice <= 0 ? 0 : (expectedProfit / purchasePrice) * 100;

  bool get isSold => status == MobileStatus.sold;
  bool get isAvailable => status.isSellable;

  /// `iPhone 13 · 128 GB · Blue`
  String get displayName {
    final parts = <String>[
      '$brand $model'.trim(),
      if (variant.trim().isNotEmpty) variant.trim(),
      if (color.trim().isNotEmpty) color.trim(),
    ];
    return parts.join(' · ');
  }

  /// `iPhone 13` — the short form used in narrow table columns.
  String get shortName => '$brand $model'.trim();

  /// The QR payload. The sticker encodes only the internal ID; every
  /// other detail is looked up from the local database at scan time, so
  /// re-pricing a handset never invalidates its printed sticker.
  String get qrPayload => internalId;

  /// Free-text haystack for the stock search box.
  String get searchIndex => [
        internalId,
        imei1,
        imei2 ?? '',
        brand,
        model,
        variant,
        color,
        ram ?? '',
        serialNumber ?? '',
        sellerSource ?? '',
        status.label,
      ].join(' ').toLowerCase();

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return searchIndex.contains(q);
  }

  Mobile copyWith({
    String? imei1,
    String? imei2,
    bool clearImei2 = false,
    String? brand,
    String? model,
    String? variant,
    String? color,
    String? ram,
    int? batteryHealth,
    bool clearBatteryHealth = false,
    MobileCondition? condition,
    List<String>? accessories,
    String? accessoriesNote,
    String? serialNumber,
    String? warranty,
    String? sellerSource,
    String? notes,
    String? imagePath,
    double? purchasePrice,
    double? sellingPrice,
    DateTime? purchaseDate,
    DateTime? soldDate,
    bool clearSoldDate = false,
    double? soldPrice,
    bool clearSoldPrice = false,
    String? billNumber,
    bool clearBillNumber = false,
    MobileStatus? status,
    String? reservedFor,
    bool clearReservedFor = false,
    DateTime? updatedAt,
  }) =>
      Mobile(
        internalId: internalId,
        imei1: imei1 ?? this.imei1,
        imei2: clearImei2 ? null : (imei2 ?? this.imei2),
        brand: brand ?? this.brand,
        model: model ?? this.model,
        variant: variant ?? this.variant,
        color: color ?? this.color,
        ram: ram ?? this.ram,
        batteryHealth:
            clearBatteryHealth ? null : (batteryHealth ?? this.batteryHealth),
        condition: condition ?? this.condition,
        accessories: accessories ?? List<String>.from(this.accessories),
        accessoriesNote: accessoriesNote ?? this.accessoriesNote,
        serialNumber: serialNumber ?? this.serialNumber,
        warranty: warranty ?? this.warranty,
        sellerSource: sellerSource ?? this.sellerSource,
        notes: notes ?? this.notes,
        imagePath: imagePath ?? this.imagePath,
        purchasePrice: purchasePrice ?? this.purchasePrice,
        sellingPrice: sellingPrice ?? this.sellingPrice,
        purchaseDate: purchaseDate ?? this.purchaseDate,
        soldDate: clearSoldDate ? null : (soldDate ?? this.soldDate),
        soldPrice: clearSoldPrice ? null : (soldPrice ?? this.soldPrice),
        billNumber: clearBillNumber ? null : (billNumber ?? this.billNumber),
        status: status ?? this.status,
        reservedFor:
            clearReservedFor ? null : (reservedFor ?? this.reservedFor),
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'internalId': internalId,
        'imei1': imei1,
        'imei2': imei2,
        'brand': brand,
        'model': model,
        'variant': variant,
        'color': color,
        'ram': ram,
        'batteryHealth': batteryHealth,
        'condition': condition.toJson(),
        'accessories': accessories,
        'accessoriesNote': accessoriesNote,
        'serialNumber': serialNumber,
        'warranty': warranty,
        'sellerSource': sellerSource,
        'notes': notes,
        'imagePath': imagePath,
        'purchasePrice': purchasePrice,
        'sellingPrice': sellingPrice,
        'purchaseDate': purchaseDate.toIso8601String(),
        'soldDate': soldDate?.toIso8601String(),
        'soldPrice': soldPrice,
        'billNumber': billNumber,
        'status': status.name,
        'reservedFor': reservedFor,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Mobile.fromJson(Map<String, dynamic> json) {
    String? s(String key) {
      final v = json[key];
      return v is String && v.trim().isNotEmpty ? v : null;
    }

    double d(String key) => (json[key] as num?)?.toDouble() ?? 0.0;

    DateTime? date(String key) {
      final v = json[key];
      return v is String ? DateTime.tryParse(v) : null;
    }

    return Mobile(
      internalId: json['internalId'] as String,
      imei1: json['imei1'] as String? ?? '',
      imei2: s('imei2'),
      brand: json['brand'] as String? ?? '',
      model: json['model'] as String? ?? '',
      variant: json['variant'] as String? ?? '',
      color: json['color'] as String? ?? '',
      ram: s('ram'),
      batteryHealth: (json['batteryHealth'] as num?)?.toInt(),
      condition: MobileCondition.fromJson(
        (json['condition'] as Map?)?.cast<String, dynamic>(),
      ),
      accessories:
          (json['accessories'] as List?)?.map((e) => '$e').toList() ?? [],
      accessoriesNote: s('accessoriesNote'),
      serialNumber: s('serialNumber'),
      warranty: s('warranty'),
      sellerSource: s('sellerSource'),
      notes: s('notes'),
      imagePath: s('imagePath'),
      purchasePrice: d('purchasePrice'),
      sellingPrice: d('sellingPrice'),
      purchaseDate: date('purchaseDate') ?? DateTime.now(),
      soldDate: date('soldDate'),
      soldPrice: (json['soldPrice'] as num?)?.toDouble(),
      billNumber: s('billNumber'),
      status: MobileStatus.fromJson(json['status'] as String?),
      reservedFor: s('reservedFor'),
      createdAt: date('createdAt') ?? DateTime.now(),
      updatedAt: date('updatedAt') ?? DateTime.now(),
    );
  }

  /// Migrates a record written by the original billing app's `Product`
  /// model. Legacy products carried a quantity; each unit becomes its own
  /// handset record, so the caller passes one [internalId] per unit.
  ///
  /// Legacy data has no IMEI, so the field is left blank and the record
  /// is flagged in notes for the shopkeeper to complete.
  factory Mobile.fromLegacyProduct(
    Map<String, dynamic> product, {
    required String internalId,
  }) {
    final price = (product['price'] as num?)?.toDouble() ?? 0.0;
    return Mobile(
      internalId: internalId,
      imei1: '',
      brand: (product['category'] as String?)?.trim().isNotEmpty == true
          ? product['category'] as String
          : 'Unknown',
      model: product['name'] as String? ?? 'Imported item',
      variant: '',
      color: '',
      purchasePrice: price,
      sellingPrice: price,
      serialNumber: product['code'] as String?,
      imagePath: (product['imagePath'] as String?)?.trim().isNotEmpty == true
          ? product['imagePath'] as String
          : null,
      notes: 'Imported from the previous billing app '
          '(${AppConstants.appVersion}). IMEI and device details need '
          'to be filled in.',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Mobile && other.internalId == internalId;

  @override
  int get hashCode => internalId.hashCode;

  @override
  String toString() => '$internalId ($displayName)';
}
