import 'package:flutter/material.dart';

import '../models/bill.dart';
import '../models/mobile.dart';
import '../services/admin/admin_auth_service.dart';
import '../services/admin/profit_calculation_service.dart';
import '../services/database/bill_database_service.dart';
import '../services/database/mobile_database_service.dart';
import '../utils/date_utils.dart';

/// The admin (financial) area.
///
/// Two jobs, kept in one place on purpose:
///
///  1. **The gate.** [isUnlocked] is the single flag the whole app uses
///     to decide whether financial data may be shown.
///  2. **The data.** Every profit, cost and valuation getter is behind
///     that gate — they return zero or empty when locked, rather than
///     relying on the UI to remember not to render them.
///
/// That is why profit lives here and not in [DashboardProvider]: a staff
/// screen holds no reference to this object, and even if it did, a locked
/// provider hands out nothing.
class AdminProvider extends ChangeNotifier {
  final AdminAuthService _auth = AdminAuthService();
  final BillDatabaseService _bills = BillDatabaseService();
  final MobileDatabaseService _mobiles = MobileDatabaseService();
  final ProfitCalculationService _calculator =
      const ProfitCalculationService();

  bool _isUnlocked = false;
  DateTime? _unlockedAt;
  String? _authError;
  bool _isAuthenticating = false;

  /// Password generated on first run, surfaced once so the owner can
  /// write it down. Cleared as soon as it has been shown.
  String? _firstRunPassword;

  DateRangePreset _preset = DateRangePreset.thisMonth;
  DateRange? _customRange;

  // Snapshot, recomputed on unlock and whenever the range changes.
  ProfitSummary _summary = ProfitSummary.empty(
    DateRange(DateTime(2000), DateTime(2100)),
  );
  StockValuation _valuation = StockValuation.empty;
  double _purchaseValueInRange = 0;

  // ─── Gate ───────────────────────────────────────────────────

  bool get isUnlocked => _isUnlocked;
  DateTime? get unlockedAt => _unlockedAt;
  String? get authError => _authError;
  bool get isAuthenticating => _isAuthenticating;
  bool get isLockedOut => _auth.isLockedOut;
  Duration get lockoutRemaining => _auth.lockoutRemaining;
  int get attemptsRemaining => _auth.attemptsRemaining;

  /// True while the credential is still the auto-generated one, so the
  /// admin dashboard can nag the owner to change it.
  bool get isUsingDefaultPassword => _auth.isUsingDefaultPassword;

  String? get firstRunPassword => _firstRunPassword;

  /// Creates the admin credential on first run.
  ///
  /// Safe to call on every start: it does nothing once a credential
  /// exists, so it can never reset a shopkeeper's password.
  Future<void> bootstrap() async {
    final generated = await _auth.bootstrapIfNeeded();
    if (generated != null) {
      _firstRunPassword = generated;
      notifyListeners();
    }
  }

  /// Clears the one-time password after it has been shown.
  void acknowledgeFirstRunPassword() {
    _firstRunPassword = null;
    notifyListeners();
  }

  /// Attempts to unlock. Returns `true` on success.
  Future<bool> unlock(String password) async {
    _isAuthenticating = true;
    _authError = null;
    notifyListeners();

    try {
      final result = await _auth.authenticate(password);
      switch (result) {
        case AdminAuthResult.success:
          _isUnlocked = true;
          _unlockedAt = DateTime.now();
          _authError = null;
          await refresh();
          return true;
        case AdminAuthResult.wrongPassword:
          _authError = attemptsRemaining > 0
              ? 'Incorrect password. $attemptsRemaining '
                  'attempt${attemptsRemaining == 1 ? '' : 's'} remaining.'
              : 'Incorrect password.';
        case AdminAuthResult.lockedOut:
          _authError = 'Too many failed attempts. Try again in '
              '${lockoutRemaining.inSeconds} seconds.';
        case AdminAuthResult.notConfigured:
          _authError =
              'No admin password is configured. Restart the application.';
      }
      return false;
    } finally {
      _isAuthenticating = false;
      notifyListeners();
    }
  }

  /// Re-locks the admin area. Called on logout, and by the shell when
  /// the user navigates away from admin.
  void lock() {
    _isUnlocked = false;
    _unlockedAt = null;
    _authError = null;
    _summary = ProfitSummary.empty(range);
    _valuation = StockValuation.empty;
    _purchaseValueInRange = 0;
    notifyListeners();
  }

  /// Returns `null` on success, or a message to show.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final error = await _auth.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    if (error == null) {
      _firstRunPassword = null;
      notifyListeners();
    }
    return error;
  }

  void clearAuthError() {
    _authError = null;
    notifyListeners();
  }

  // ─── Reporting period ───────────────────────────────────────

  DateRangePreset get preset => _preset;
  DateRange? get customRange => _customRange;

  DateRange get range =>
      AppDateUtils.resolve(_preset, custom: _customRange);

  Future<void> setPreset(DateRangePreset preset) async {
    _preset = preset;
    await refresh();
  }

  Future<void> setCustomRange(DateRange range) async {
    _customRange = range;
    _preset = DateRangePreset.custom;
    await refresh();
  }

  // ─── Protected data ─────────────────────────────────────────
  //
  // Every getter below returns a zero value while locked. The gate is
  // enforced here, not in the widgets.

  ProfitSummary get summary =>
      _isUnlocked ? _summary : ProfitSummary.empty(range);

  StockValuation get stockValuation =>
      _isUnlocked ? _valuation : StockValuation.empty;

  /// Money taken in the selected period.
  double get totalSales => _isUnlocked ? _summary.totalSales : 0;

  /// Margin earned in the selected period.
  double get totalProfit => _isUnlocked ? _summary.grossProfit : 0;

  /// Cash spent acquiring stock in the selected period.
  double get purchaseValue => _isUnlocked ? _purchaseValueInRange : 0;

  /// Cost of the unsold stock currently on the shelf.
  double get currentStockValue =>
      _isUnlocked ? _valuation.purchaseValue : 0;

  /// What that stock would fetch at list prices.
  double get currentStockRetailValue =>
      _isUnlocked ? _valuation.retailValue : 0;

  double get marginPercent => _isUnlocked ? _summary.marginPercent : 0;

  int get unitsSold => _isUnlocked ? _summary.unitsSold : 0;

  double get averageProfitPerUnit =>
      _isUnlocked ? _summary.averageProfitPerUnit : 0;

  double get averageDaysToSell => _isUnlocked
      ? _calculator.averageDaysToSell(_mobiles.getAll())
      : 0;

  List<MobileProfitLine> get profitPerMobile => _isUnlocked
      ? _calculator.profitPerMobile(_bills.getAll(), range)
      : const [];

  List<Mobile> get purchasesInRange => _isUnlocked
      ? _calculator.purchasesInRange(_mobiles.getAll(), range)
      : const [];

  Map<String, double> get purchaseBySeller => _isUnlocked
      ? _calculator.purchaseBySeller(_mobiles.getAll(), range)
      : const {};

  Map<String, double> get profitByBrand => _isUnlocked
      ? _calculator.profitByBrand(_bills.getAll(), range)
      : const {};

  Map<DateTime, double> get profitByDay => _isUnlocked
      ? _calculator.profitByDay(_bills.getAll(), range)
      : const {};

  Map<DateTime, double> get salesByDay => _isUnlocked
      ? _calculator.salesByDay(_bills.getAll(), range)
      : const {};

  Map<String, int> get unitsByBrand =>
      _isUnlocked ? _bills.unitsByBrand(range: range) : const {};

  Map<String, double> get revenueByPaymentMethod =>
      _isUnlocked ? _bills.revenueByPaymentMethod(range: range) : const {};

  List<Bill> get billsInRange =>
      _isUnlocked ? _bills.getInRange(range) : const [];

  List<Mobile> get stockOnHand => _isUnlocked
      ? _mobiles.getAll().where((m) => m.status.isOnHand).toList()
      : const [];

  List<Mobile> agedStock({int thresholdDays = 60}) => _isUnlocked
      ? _calculator.agedStock(_mobiles.getAll(), thresholdDays: thresholdDays)
      : const [];

  /// Recomputes the snapshot. No-op while locked.
  Future<void> refresh() async {
    if (!_isUnlocked) return;

    final bills = _bills.getAll();
    final mobiles = _mobiles.getAll();
    final period = range;

    _summary = _calculator.summarise(bills, period);
    _valuation = _calculator.valueStock(mobiles);
    _purchaseValueInRange =
        _calculator.purchaseValueInRange(mobiles, period);

    notifyListeners();
  }
}
