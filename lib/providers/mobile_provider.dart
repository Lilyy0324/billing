import 'package:flutter/material.dart';

import '../models/mobile.dart';
import '../models/stock_transaction.dart';
import '../services/database/hive_service.dart';
import '../services/database/mobile_database_service.dart';

/// Why a scanned code could not be turned into a billable handset.
enum ScanOutcome {
  found,
  notFound,
  alreadySold,
  inService,
  reserved;

  /// Message shown to the user. Wording comes straight from the
  /// requirement so staff see consistent, plain language.
  String get message => switch (this) {
        ScanOutcome.found => '',
        ScanOutcome.notFound => 'No mobile found for this QR.',
        ScanOutcome.alreadySold => 'This mobile has already been sold.',
        ScanOutcome.inService => 'Mobile currently unavailable — '
            'it is marked as in service.',
        ScanOutcome.reserved => 'This mobile is reserved.',
      };

  /// Reserved handsets can still be billed after a confirmation; the
  /// others cannot.
  bool get canProceed =>
      this == ScanOutcome.found || this == ScanOutcome.reserved;
}

/// Result of resolving a scanned or typed code.
class ScanResult {
  final ScanOutcome outcome;
  final Mobile? mobile;
  final String scannedValue;

  const ScanResult({
    required this.outcome,
    required this.scannedValue,
    this.mobile,
  });

  bool get isSuccess => outcome == ScanOutcome.found;
  bool get canProceed => outcome.canProceed && mobile != null;
  String get message => outcome.message;
}

/// Stock inventory state.
///
/// Holds the current search/filter/sort selection and the resulting list.
/// Financial totals are deliberately absent — profit, purchase value and
/// stock valuation belong to [AdminProvider] and are gated behind the
/// admin password.
class MobileProvider extends ChangeNotifier {
  final MobileDatabaseService _db = MobileDatabaseService();

  List<Mobile> _all = [];
  List<Mobile> _filtered = [];

  String _search = '';
  MobileStatus? _statusFilter;
  String? _brandFilter;
  MobileSort _sort = MobileSort.newestFirst;

  bool _isLoading = false;
  String? _lastError;

  // ─── Reads ──────────────────────────────────────────────────

  /// The filtered, sorted list the stock screen renders.
  List<Mobile> get mobiles => _filtered;

  /// Everything in stock, ignoring filters.
  List<Mobile> get allMobiles => _all;

  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  String get search => _search;
  MobileStatus? get statusFilter => _statusFilter;
  String? get brandFilter => _brandFilter;
  MobileSort get sort => _sort;

  bool get hasActiveFilters =>
      _search.isNotEmpty || _statusFilter != null || _brandFilter != null;

  bool get isEmpty => _all.isEmpty;
  bool get hasNoResults => _all.isNotEmpty && _filtered.isEmpty;

  List<String> get brands => _db.getBrands();

  // Operational counts, safe for the staff dashboard.
  int get totalCount => _all.length;
  int get inStockCount => _countBy(MobileStatus.inStock);
  int get reservedCount => _countBy(MobileStatus.reserved);
  int get soldCount => _countBy(MobileStatus.sold);
  int get serviceCount => _countBy(MobileStatus.service);
  int get returnedCount => _countBy(MobileStatus.returned);

  int _countBy(MobileStatus status) =>
      _all.where((m) => m.status == status).length;

  Map<MobileStatus, int> get countsByStatus => {
        for (final status in MobileStatus.values) status: _countBy(status),
      };

  /// Handsets added most recently, for the dashboard feed.
  List<Mobile> recentlyAdded({int limit = 5}) {
    final sorted = List<Mobile>.from(_all)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.length <= limit ? sorted : sorted.sublist(0, limit);
  }

  /// The ID the next handset will receive, for the Add Mobile form.
  String peekNextInternalId() => _db.peekNextId();

  Mobile? getById(String internalId) => _db.getById(internalId);

  List<StockTransaction> historyFor(String internalId) =>
      _db.getTransactions(mobileInternalId: internalId);

  List<StockTransaction> recentActivity({int limit = 12}) =>
      _db.getTransactions(limit: limit);

  // ─── Loading ────────────────────────────────────────────────

  Future<void> load() async {
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      _all = _db.getAll();
      _applyFilters();
    } on DatabaseException catch (e) {
      _lastError = e.message;
    } catch (_) {
      _lastError = 'Unable to load the stock list. Please try again.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ─── Filtering ──────────────────────────────────────────────

  void setSearch(String value) {
    if (_search == value) return;
    _search = value;
    _applyFilters();
    notifyListeners();
  }

  void setStatusFilter(MobileStatus? status) {
    _statusFilter = status;
    _applyFilters();
    notifyListeners();
  }

  void setBrandFilter(String? brand) {
    _brandFilter = brand;
    _applyFilters();
    notifyListeners();
  }

  void setSort(MobileSort sort) {
    _sort = sort;
    _applyFilters();
    notifyListeners();
  }

  void clearFilters() {
    _search = '';
    _statusFilter = null;
    _brandFilter = null;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    _filtered = _db.query(
      search: _search,
      status: _statusFilter,
      brand: _brandFilter,
      sort: _sort,
    );
  }

  // ─── Scanning ───────────────────────────────────────────────

  /// Resolves a scanned or typed code to a handset and checks whether it
  /// can be sold.
  ///
  /// This is the single lookup path used by both the handheld scanner and
  /// the manual-entry box, so the two behave identically.
  ScanResult resolveScan(String rawValue) {
    final mobile = _db.findByScan(rawValue);

    if (mobile == null) {
      return ScanResult(
        outcome: ScanOutcome.notFound,
        scannedValue: rawValue,
      );
    }

    final outcome = switch (mobile.status) {
      MobileStatus.sold => ScanOutcome.alreadySold,
      MobileStatus.service => ScanOutcome.inService,
      MobileStatus.reserved => ScanOutcome.reserved,
      MobileStatus.inStock || MobileStatus.returned => ScanOutcome.found,
    };

    return ScanResult(
      outcome: outcome,
      mobile: mobile,
      scannedValue: rawValue,
    );
  }

  // ─── Writes ─────────────────────────────────────────────────

  /// Allocates an internal ID and saves a new handset.
  ///
  /// [draft]'s `internalId` is ignored — the real one is allocated here,
  /// which is what guarantees the user cannot supply their own.
  ///
  /// Throws [DuplicateEntryException] for a repeated IMEI so the form can
  /// attach the error to the right field.
  Future<Mobile> addMobile(Mobile draft, {String? performedBy}) async {
    final internalId = await _db.reserveNextId();

    final mobile = Mobile(
      internalId: internalId,
      imei1: draft.imei1.trim(),
      imei2: draft.imei2?.trim().isEmpty ?? true ? null : draft.imei2!.trim(),
      brand: draft.brand.trim(),
      model: draft.model.trim(),
      variant: draft.variant.trim(),
      color: draft.color.trim(),
      ram: draft.ram,
      batteryHealth: draft.batteryHealth,
      condition: draft.condition,
      accessories: draft.accessories,
      accessoriesNote: draft.accessoriesNote,
      serialNumber: draft.serialNumber,
      warranty: draft.warranty,
      sellerSource: draft.sellerSource,
      notes: draft.notes,
      imagePath: draft.imagePath,
      purchasePrice: draft.purchasePrice,
      sellingPrice: draft.sellingPrice,
      purchaseDate: draft.purchaseDate,
      status: MobileStatus.inStock,
    );

    final saved = await _db.add(mobile, performedBy: performedBy);
    await load();
    return saved;
  }

  Future<Mobile> updateMobile(Mobile mobile, {String? performedBy}) async {
    final saved = await _db.update(mobile, performedBy: performedBy);
    await load();
    return saved;
  }

  Future<Mobile> changeStatus(
    String internalId,
    MobileStatus status, {
    String? note,
    String? reservedFor,
    String? performedBy,
  }) async {
    final saved = await _db.changeStatus(
      internalId,
      status,
      note: note,
      reservedFor: reservedFor,
      performedBy: performedBy,
    );
    await load();
    return saved;
  }

  /// Marks a handset sold. Called by the billing flow after the bill is
  /// written, never directly from a screen.
  Future<void> markSold(
    String internalId, {
    required String billNumber,
    required double soldPrice,
    String? customerName,
    String? performedBy,
  }) async {
    await _db.markSold(
      internalId,
      billNumber: billNumber,
      soldPrice: soldPrice,
      customerName: customerName,
      performedBy: performedBy,
    );
    await load();
  }

  /// Deletes a handset. The caller must have confirmed with the user
  /// first; sold handsets are refused by the database layer.
  Future<void> deleteMobile(String internalId, {String? performedBy}) async {
    await _db.remove(internalId, performedBy: performedBy);
    await load();
  }

  // ─── Validation helpers for the form ────────────────────────

  /// Whether an IMEI is free, and if not, which handset holds it.
  ///
  /// The form calls this on blur so the duplicate is reported while the
  /// user is still in the field, rather than on submit.
  Mobile? imeiOwner(String imei, {String? excludingInternalId}) =>
      _db.findImeiOwner(imei, excludingInternalId: excludingInternalId);

  bool isImeiTaken(String imei, {String? excludingInternalId}) =>
      _db.imeiExists(imei, excludingInternalId: excludingInternalId);

  void clearError() {
    _lastError = null;
    notifyListeners();
  }
}
