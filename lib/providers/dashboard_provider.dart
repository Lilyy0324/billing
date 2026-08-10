import 'package:flutter/material.dart';

import '../models/bill.dart';
import '../models/mobile.dart';
import '../models/stock_transaction.dart';
import '../services/database/bill_database_service.dart';
import '../services/database/customer_database_service.dart';
import '../services/database/mobile_database_service.dart';
import '../utils/date_utils.dart';

/// Operational figures for the staff dashboard.
///
/// **Everything here is deliberately non-financial from the shop's point
/// of view.** Counts, activity and today's takings are fine for a person
/// at the counter — they handled that money. Profit, purchase cost and
/// stock valuation are not here at all: they live in [AdminProvider],
/// behind the admin password. Keeping them in separate providers means a
/// staff screen cannot accidentally read a protected figure, because the
/// getter simply does not exist on this object.
class DashboardProvider extends ChangeNotifier {
  final MobileDatabaseService _mobiles = MobileDatabaseService();
  final BillDatabaseService _bills = BillDatabaseService();
  final CustomerDatabaseService _customers = CustomerDatabaseService();

  bool _isLoading = false;
  DateTime? _lastRefreshed;

  // Snapshot, refreshed on load so the dashboard does not re-walk the
  // database on every rebuild.
  int _inStock = 0;
  int _reserved = 0;
  int _inService = 0;
  int _soldToday = 0;
  int _billsToday = 0;
  double _revenueToday = 0;
  int _addedToday = 0;
  int _totalCustomers = 0;
  Map<MobileStatus, int> _statusCounts = const {};
  Map<DateTime, int> _unitsByDay = const {};
  Map<DateTime, double> _revenueByDay = const {};
  List<Bill> _recentBills = const [];
  List<Mobile> _recentStock = const [];
  List<StockTransaction> _recentActivity = const [];

  bool get isLoading => _isLoading;
  DateTime? get lastRefreshed => _lastRefreshed;

  // ─── Headline tiles ─────────────────────────────────────────

  /// Handsets physically available to sell right now.
  int get phonesInStock => _inStock;
  int get phonesReserved => _reserved;
  int get phonesInService => _inService;

  /// Handsets sold today, counted across bill lines — a two-phone bill
  /// counts as two.
  int get soldToday => _soldToday;

  int get billsToday => _billsToday;

  /// Money taken today. Visible to staff because they took it; it is
  /// revenue, not margin.
  double get revenueToday => _revenueToday;

  int get addedToday => _addedToday;
  int get totalCustomers => _totalCustomers;

  Map<MobileStatus, int> get statusCounts => _statusCounts;

  /// Units sold per day over the last week, oldest first.
  Map<DateTime, int> get unitsByDay => _unitsByDay;

  /// Revenue per day over the last week, oldest first.
  Map<DateTime, double> get revenueByDay => _revenueByDay;

  List<Bill> get recentBills => _recentBills;
  List<Mobile> get recentStock => _recentStock;
  List<StockTransaction> get recentActivity => _recentActivity;

  bool get isEmpty =>
      _statusCounts.values.fold(0, (a, b) => a + b) == 0 &&
      _recentBills.isEmpty;

  /// Handsets sitting unsold for a long time — an operational nudge to
  /// re-check pricing. Shows counts only, no money.
  int agedStockCount({int thresholdDays = 60}) {
    final now = DateTime.now();
    return _mobiles
        .getAll()
        .where((m) =>
            m.status.isOnHand &&
            now.difference(m.purchaseDate).inDays >= thresholdDays)
        .length;
  }

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();

    try {
      final mobiles = _mobiles.getAll();
      final today = AppDateUtils.startOfDay(DateTime.now());

      _statusCounts = {
        for (final status in MobileStatus.values)
          status: mobiles.where((m) => m.status == status).length,
      };
      _inStock = _statusCounts[MobileStatus.inStock] ?? 0;
      _reserved = _statusCounts[MobileStatus.reserved] ?? 0;
      _inService = _statusCounts[MobileStatus.service] ?? 0;

      _addedToday = mobiles
          .where((m) => AppDateUtils.isSameDay(m.createdAt, today))
          .length;

      _soldToday = _bills.todayUnitsSold();
      _billsToday = _bills.todayCount();
      _revenueToday = _bills.todayRevenue();

      _unitsByDay = _bills.unitsByDay(days: 7);
      _revenueByDay = _bills.revenueByDay(days: 7);

      _recentBills = _bills.getRecent(limit: 6);
      _recentStock = (List<Mobile>.from(mobiles)
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
          .take(6)
          .toList();
      _recentActivity = _mobiles.getTransactions(limit: 12);

      _totalCustomers = _customers.count;
      _lastRefreshed = DateTime.now();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refreshes after a sale or stock change so tiles do not go stale.
  Future<void> refresh() => load();
}
