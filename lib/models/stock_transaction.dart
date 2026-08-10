import 'mobile.dart';

/// Kind of stock event.
enum StockTransactionType {
  added,
  edited,
  reserved,
  unreserved,
  sold,
  returned,
  sentToService,
  backFromService,
  qrPrinted,
  removed;

  static StockTransactionType fromJson(String? raw) =>
      StockTransactionType.values.firstWhere(
        (t) => t.name == raw,
        orElse: () => StockTransactionType.edited,
      );

  String get label => switch (this) {
        StockTransactionType.added => 'Mobile added',
        StockTransactionType.edited => 'Details updated',
        StockTransactionType.reserved => 'Reserved',
        StockTransactionType.unreserved => 'Reservation released',
        StockTransactionType.sold => 'Sold',
        StockTransactionType.returned => 'Returned',
        StockTransactionType.sentToService => 'Sent to service',
        StockTransactionType.backFromService => 'Back from service',
        StockTransactionType.qrPrinted => 'QR label printed',
        StockTransactionType.removed => 'Removed from stock',
      };
}

/// An immutable audit-log entry for one handset.
///
/// The device description is denormalised onto the entry so the activity
/// feed and reports still read correctly for a handset that was later
/// edited — and so history survives even if the mobile record is
/// eventually removed.
class StockTransaction {
  final String id;
  final String mobileInternalId;
  final StockTransactionType type;
  final DateTime timestamp;

  final String deviceName;

  /// Status before and after the event, where the event changed status.
  final MobileStatus? fromStatus;
  final MobileStatus? toStatus;

  /// Money attached to the event: purchase price on `added`, sale price
  /// on `sold`. Admin-only in the UI.
  final double? amount;

  final String? billNumber;
  final String? note;

  /// Who performed it, from the staff session.
  final String? performedBy;

  StockTransaction({
    required this.id,
    required this.mobileInternalId,
    required this.type,
    required this.deviceName,
    DateTime? timestamp,
    this.fromStatus,
    this.toStatus,
    this.amount,
    this.billNumber,
    this.note,
    this.performedBy,
  }) : timestamp = timestamp ?? DateTime.now();

  /// A one-line human summary for the dashboard activity feed.
  String get summary {
    final base = '${type.label} — $mobileInternalId';
    if (deviceName.trim().isEmpty) return base;
    return '$base ($deviceName)';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'mobileInternalId': mobileInternalId,
        'type': type.name,
        'timestamp': timestamp.toIso8601String(),
        'deviceName': deviceName,
        'fromStatus': fromStatus?.name,
        'toStatus': toStatus?.name,
        'amount': amount,
        'billNumber': billNumber,
        'note': note,
        'performedBy': performedBy,
      };

  factory StockTransaction.fromJson(Map<String, dynamic> json) =>
      StockTransaction(
        id: json['id'] as String,
        mobileInternalId: json['mobileInternalId'] as String? ?? '',
        type: StockTransactionType.fromJson(json['type'] as String?),
        timestamp:
            DateTime.tryParse(json['timestamp'] as String? ?? '') ??
                DateTime.now(),
        deviceName: json['deviceName'] as String? ?? '',
        fromStatus: json['fromStatus'] == null
            ? null
            : MobileStatus.fromJson(json['fromStatus'] as String?),
        toStatus: json['toStatus'] == null
            ? null
            : MobileStatus.fromJson(json['toStatus'] as String?),
        amount: (json['amount'] as num?)?.toDouble(),
        billNumber: json['billNumber'] as String?,
        note: json['note'] as String?,
        performedBy: json['performedBy'] as String?,
      );

  @override
  String toString() => summary;
}
