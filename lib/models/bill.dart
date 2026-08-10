import 'bill_item.dart';

// Re-exported so the many call sites that do `import '../models/bill.dart'`
// and then use `BillItem` keep compiling after the split.
export 'bill_item.dart';

/// A completed sale.
///
/// Bills are append-only history. Once written they are never edited —
/// they can be reprinted, but the amounts, the device snapshot and the
/// customer on them are fixed, because they are the shop's record of
/// what actually changed hands.
class Bill {
  final String id;
  final String billNumber;
  final DateTime dateTime;

  String customerId;
  String customerName;
  String customerPhone;

  final List<BillItem> items;

  /// Bill-level discount, on top of any per-line discounts.
  double discount;
  double taxPercentage;

  /// Total charged, stored rather than recomputed so a later change to
  /// tax or rounding rules cannot silently rewrite past bills.
  double grandTotal;

  String paymentMethod;
  double amountPaid;
  String? notes;

  Bill({
    required this.id,
    required this.billNumber,
    required this.dateTime,
    required this.items,
    required this.grandTotal,
    this.customerId = '',
    this.customerName = '',
    this.customerPhone = '',
    this.discount = 0.0,
    this.taxPercentage = 0.0,
    this.paymentMethod = 'Cash',
    double? amountPaid,
    this.notes,
  }) : amountPaid = amountPaid ?? grandTotal;

  // ─── Derived ────────────────────────────────────────────────

  /// Sum of line totals, i.e. after per-line discounts but before the
  /// bill-level discount and tax.
  double get subtotal => items.fold(0.0, (sum, item) => sum + item.total);

  double get taxableAmount =>
      (subtotal - discount).clamp(0, double.infinity);

  double get taxAmount => taxableAmount * taxPercentage / 100;

  /// What the total *should* be from the current line data. [grandTotal]
  /// is the authoritative stored figure; this exists so reports can flag
  /// a bill whose stored total no longer reconciles.
  double get computedTotal => taxableAmount + taxAmount;

  double get balanceDue =>
      (grandTotal - amountPaid).clamp(0, double.infinity);

  bool get isFullyPaid => balanceDue <= 0.01;

  /// Admin-only. Total cost of the handsets on this bill.
  double get totalCost =>
      items.fold(0.0, (sum, item) => sum + item.purchasePrice);

  /// Admin-only. Profit banked on this bill, after the bill-level
  /// discount is absorbed. Tax is excluded: it is collected on behalf of
  /// the government, not earned.
  double get profit => taxableAmount - totalCost;

  int get itemCount => items.length;

  /// Internal IDs of every handset sold on this bill — used to find the
  /// bill from a mobile, and to mark those handsets sold.
  List<String> get mobileIds =>
      items.map((i) => i.mobileInternalId).toList(growable: false);

  bool get hasCustomer => customerName.trim().isNotEmpty;

  /// Free-text haystack for the bill history search box.
  String get searchIndex => [
        billNumber,
        customerName,
        customerPhone,
        paymentMethod,
        ...items.map((i) => '${i.mobileInternalId} ${i.imei1} '
            '${i.imei2 ?? ''} ${i.displayName}'),
      ].join(' ').toLowerCase();

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return searchIndex.contains(q);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'billNumber': billNumber,
        'dateTime': dateTime.toIso8601String(),
        'customerId': customerId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'items': items.map((e) => e.toJson()).toList(),
        'discount': discount,
        'taxPercentage': taxPercentage,
        'grandTotal': grandTotal,
        'paymentMethod': paymentMethod,
        'amountPaid': amountPaid,
        'notes': notes,
      };

  factory Bill.fromJson(Map<String, dynamic> json) {
    final grandTotal = (json['grandTotal'] as num?)?.toDouble() ?? 0.0;
    return Bill(
      id: json['id'] as String,
      billNumber: json['billNumber'] as String,
      dateTime: DateTime.tryParse(json['dateTime'] as String? ?? '') ??
          DateTime.now(),
      customerId: json['customerId'] as String? ?? '',
      customerName: json['customerName'] as String? ?? '',
      customerPhone: json['customerPhone'] as String? ?? '',
      items: (json['items'] as List? ?? [])
          .map((e) => BillItem.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
      discount: (json['discount'] as num?)?.toDouble() ?? 0.0,
      taxPercentage: (json['taxPercentage'] as num?)?.toDouble() ?? 0.0,
      grandTotal: grandTotal,
      paymentMethod: json['paymentMethod'] as String? ?? 'Cash',
      // Bills written before payment tracking existed were all settled
      // at the counter, so default to fully paid rather than showing a
      // phantom balance due on every historical bill.
      amountPaid: (json['amountPaid'] as num?)?.toDouble() ?? grandTotal,
      notes: json['notes'] as String?,
    );
  }

  @override
  bool operator ==(Object other) => other is Bill && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '$billNumber (${items.length} item(s))';
}
