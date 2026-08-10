/// A shop customer.
///
/// [totalPurchases] and [purchaseCount] are denormalised running totals
/// maintained when a bill is saved, so the customer list can show spend
/// without loading every bill. Bill history remains the source of truth
/// and is what the customer details screen reads.
class Customer {
  final String id;
  String name;
  String phone;
  String email;
  String address;
  String? notes;
  final DateTime createdAt;
  double totalPurchases;
  int purchaseCount;
  DateTime? lastPurchaseAt;

  Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.address = '',
    this.notes,
    DateTime? createdAt,
    this.totalPurchases = 0.0,
    this.purchaseCount = 0,
    this.lastPurchaseAt,
  }) : createdAt = createdAt ?? DateTime.now();

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  bool get hasContact => phone.trim().isNotEmpty || email.trim().isNotEmpty;

  String get searchIndex =>
      '$name $phone $email $address'.toLowerCase();

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return searchIndex.contains(q);
  }

  Customer copyWith({
    String? name,
    String? phone,
    String? email,
    String? address,
    String? notes,
    double? totalPurchases,
    int? purchaseCount,
    DateTime? lastPurchaseAt,
  }) =>
      Customer(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        address: address ?? this.address,
        notes: notes ?? this.notes,
        createdAt: createdAt,
        totalPurchases: totalPurchases ?? this.totalPurchases,
        purchaseCount: purchaseCount ?? this.purchaseCount,
        lastPurchaseAt: lastPurchaseAt ?? this.lastPurchaseAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'email': email,
        'address': address,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'totalPurchases': totalPurchases,
        'purchaseCount': purchaseCount,
        'lastPurchaseAt': lastPurchaseAt?.toIso8601String(),
      };

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        address: json['address'] as String? ?? '',
        notes: json['notes'] as String?,
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
                DateTime.now(),
        totalPurchases: (json['totalPurchases'] as num?)?.toDouble() ?? 0.0,
        purchaseCount: (json['purchaseCount'] as num?)?.toInt() ?? 0,
        lastPurchaseAt:
            DateTime.tryParse(json['lastPurchaseAt'] as String? ?? ''),
      );

  @override
  bool operator ==(Object other) => other is Customer && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => name;
}
