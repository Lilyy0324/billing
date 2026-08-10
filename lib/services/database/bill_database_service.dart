import '../../models/bill.dart';
import '../../utils/date_utils.dart';
import 'hive_service.dart';

/// Bill persistence.
///
/// Bills are append-only: there is a `save`, a `getBy…` family and a
/// `remove` guarded by the UI, but no `update`. A bill is what the
/// customer was actually charged, so correcting one means issuing a new
/// one, not rewriting history.
class BillDatabaseService {
  static final BillDatabaseService _instance =
      BillDatabaseService._internal();
  factory BillDatabaseService() => _instance;
  BillDatabaseService._internal();

  final HiveService _hive = HiveService();

  // ─── Reads ──────────────────────────────────────────────────

  /// Every bill, newest first.
  List<Bill> getAll() {
    final box = _hive.billsBox;
    final out = <Bill>[];
    for (final key in box.keys) {
      if (!HiveService.isEntityKey(key)) continue;
      final raw = box.get(key);
      if (raw is! Map) continue;
      try {
        out.add(Bill.fromJson(Map<String, dynamic>.from(raw)));
      } catch (_) {
        continue;
      }
    }
    out.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return out;
  }

  Bill? getById(String id) {
    final raw = _hive.billsBox.get(id);
    if (raw is! Map) return null;
    try {
      return Bill.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  Bill? getByNumber(String billNumber) {
    final target = billNumber.trim().toUpperCase();
    for (final bill in getAll()) {
      if (bill.billNumber.toUpperCase() == target) return bill;
    }
    return null;
  }

  /// The bill that sold a given handset — the "view bill" link on the
  /// mobile details screen.
  Bill? getByMobileId(String internalId) {
    for (final bill in getAll()) {
      if (bill.mobileIds.contains(internalId)) return bill;
    }
    return null;
  }

  /// Bills containing a handset with this IMEI, for warranty lookups
  /// where the customer brings the phone but not the receipt.
  List<Bill> getByImei(String imei) {
    final target = imei.trim();
    if (target.isEmpty) return const [];
    return getAll()
        .where((b) => b.items
            .any((i) => i.imei1 == target || i.imei2 == target))
        .toList();
  }

  List<Bill> getByCustomer(String customerId) {
    if (customerId.trim().isEmpty) return const [];
    return getAll().where((b) => b.customerId == customerId).toList();
  }

  List<Bill> getInRange(DateRange range) =>
      getAll().where((b) => range.contains(b.dateTime)).toList();

  List<Bill> getToday() => getAll()
      .where((b) => AppDateUtils.isToday(b.dateTime))
      .toList();

  /// Free-text search across bill number, customer, internal ID and IMEI.
  List<Bill> search(String query) {
    if (query.trim().isEmpty) return getAll();
    return getAll().where((b) => b.matches(query)).toList();
  }

  List<Bill> getRecent({int limit = 10}) {
    final all = getAll();
    return all.length <= limit ? all : all.sublist(0, limit);
  }

  int get count => getAll().length;

  // ─── Aggregates ─────────────────────────────────────────────

  double totalRevenue({DateRange? range}) {
    final bills = range == null ? getAll() : getInRange(range);
    return bills.fold(0.0, (sum, b) => sum + b.grandTotal);
  }

  /// Admin-only. Sale value minus handset cost, tax excluded.
  double totalProfit({DateRange? range}) {
    final bills = range == null ? getAll() : getInRange(range);
    return bills.fold(0.0, (sum, b) => sum + b.profit);
  }

  double todayRevenue() =>
      getToday().fold(0.0, (sum, b) => sum + b.grandTotal);

  int todayCount() => getToday().length;

  /// Handsets sold today, counted across bill lines rather than bills —
  /// one bill can carry two phones.
  int todayUnitsSold() =>
      getToday().fold(0, (sum, b) => sum + b.itemCount);

  /// Revenue per day over the last [days] days, oldest first. Drives the
  /// dashboard activity chart.
  Map<DateTime, double> revenueByDay({int days = 7}) {
    final buckets = <DateTime, double>{
      for (final day in AppDateUtils.lastDays(days)) day: 0.0,
    };
    for (final bill in getAll()) {
      final day = AppDateUtils.startOfDay(bill.dateTime);
      if (buckets.containsKey(day)) {
        buckets[day] = buckets[day]! + bill.grandTotal;
      }
    }
    return buckets;
  }

  /// Units sold per day over the last [days] days, oldest first.
  Map<DateTime, int> unitsByDay({int days = 7}) {
    final buckets = <DateTime, int>{
      for (final day in AppDateUtils.lastDays(days)) day: 0,
    };
    for (final bill in getAll()) {
      final day = AppDateUtils.startOfDay(bill.dateTime);
      if (buckets.containsKey(day)) {
        buckets[day] = buckets[day]! + bill.itemCount;
      }
    }
    return buckets;
  }

  /// Units sold per brand, highest first — the "what actually moves"
  /// figure for the admin sales analysis.
  Map<String, int> unitsByBrand({DateRange? range}) {
    final bills = range == null ? getAll() : getInRange(range);
    final counts = <String, int>{};
    for (final bill in bills) {
      for (final item in bill.items) {
        final brand = item.brand.trim().isEmpty ? 'Unknown' : item.brand.trim();
        counts[brand] = (counts[brand] ?? 0) + 1;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }

  Map<String, double> revenueByPaymentMethod({DateRange? range}) {
    final bills = range == null ? getAll() : getInRange(range);
    final totals = <String, double>{};
    for (final bill in bills) {
      totals[bill.paymentMethod] =
          (totals[bill.paymentMethod] ?? 0) + bill.grandTotal;
    }
    return totals;
  }

  // ─── Writes ─────────────────────────────────────────────────

  /// Persists a completed bill.
  ///
  /// Marking the sold handsets and updating customer totals are done by
  /// `BillingProvider`, which owns the whole checkout sequence — this
  /// method only writes the bill row.
  Future<Bill> save(Bill bill) async {
    try {
      await _hive.billsBox.put(bill.id, bill.toJson());
      return bill;
    } catch (e) {
      throw DatabaseException(
        'Unable to save the bill. Please try again.',
        e,
      );
    }
  }

  /// Deletes a bill. Guarded behind an admin confirmation in the UI,
  /// since it breaks the link from a sold handset back to its sale.
  Future<void> remove(String id) => _hive.billsBox.delete(id);

  Future<void> restoreAll(List<Bill> bills) async {
    final box = _hive.billsBox;
    for (final bill in bills) {
      await box.put(bill.id, bill.toJson());
    }
  }
}
