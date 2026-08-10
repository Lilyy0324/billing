import '../../models/mobile.dart';
import '../../models/stock_transaction.dart';
import '../../utils/constants.dart';
import '../../utils/id_generator.dart';
import 'hive_service.dart';

/// Sort orders offered by the stock screen.
enum MobileSort {
  newestFirst,
  oldestFirst,
  internalIdAsc,
  internalIdDesc,
  priceHighToLow,
  priceLowToHigh,
  brandAsc;

  String get label => switch (this) {
        MobileSort.newestFirst => 'Newest first',
        MobileSort.oldestFirst => 'Oldest first',
        MobileSort.internalIdAsc => 'Internal ID ↑',
        MobileSort.internalIdDesc => 'Internal ID ↓',
        MobileSort.priceHighToLow => 'Price: high to low',
        MobileSort.priceLowToHigh => 'Price: low to high',
        MobileSort.brandAsc => 'Brand A–Z',
      };
}

/// Raised when a save would break a uniqueness rule.
///
/// Separate from [DatabaseException] because the caller shows it on a
/// specific form field rather than as a generic failure.
class DuplicateEntryException implements Exception {
  final String message;
  final String field;

  const DuplicateEntryException(this.message, this.field);

  @override
  String toString() => message;
}

/// Stock persistence for individual handsets.
///
/// Each handset is one row keyed by its internal ID. There is no
/// quantity column anywhere in this class — that is the point.
///
/// Two invariants are enforced here rather than in the UI, so they hold
/// no matter which screen is saving:
///   1. Internal IDs are allocated by the app and never collide.
///   2. An IMEI appears at most once across the whole database.
class MobileDatabaseService {
  static final MobileDatabaseService _instance =
      MobileDatabaseService._internal();
  factory MobileDatabaseService() => _instance;
  MobileDatabaseService._internal();

  final HiveService _hive = HiveService();

  // ─── Reads ──────────────────────────────────────────────────

  List<Mobile> getAll() {
    final box = _hive.mobilesBox;
    final out = <Mobile>[];
    for (final key in box.keys) {
      if (!HiveService.isEntityKey(key)) continue;
      final raw = box.get(key);
      if (raw is! Map) continue;
      try {
        out.add(Mobile.fromJson(Map<String, dynamic>.from(raw)));
      } catch (_) {
        // A single corrupt row must not take down the whole stock list.
        continue;
      }
    }
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  Mobile? getById(String? internalId) {
    if (internalId == null || internalId.trim().isEmpty) return null;
    final raw = _hive.mobilesBox.get(IdGenerator.normaliseScan(internalId));
    if (raw is! Map) return null;
    try {
      return Mobile.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  /// Resolves a raw scan from the handheld scanner.
  ///
  /// The sticker encodes the internal ID, but staff also scan the IMEI
  /// barcode printed on the handset's own label or box, so both are
  /// accepted.
  Mobile? findByScan(String rawScan) {
    final value = IdGenerator.normaliseScan(rawScan);
    if (value.isEmpty) return null;
    return getById(value) ?? getByImei(value);
  }

  Mobile? getByImei(String imei) {
    final target = imei.trim();
    if (target.isEmpty) return null;
    for (final mobile in getAll()) {
      if (mobile.imei1 == target || mobile.imei2 == target) return mobile;
    }
    return null;
  }

  bool exists(String internalId) =>
      _hive.mobilesBox.containsKey(IdGenerator.normaliseScan(internalId));

  /// Whether [imei] is already registered.
  ///
  /// [excludingInternalId] lets the edit screen save a handset without
  /// tripping over that handset's own IMEI.
  bool imeiExists(String imei, {String? excludingInternalId}) {
    final target = imei.trim();
    if (target.isEmpty) return false;
    for (final mobile in getAll()) {
      if (mobile.internalId == excludingInternalId) continue;
      if (mobile.imei1 == target || mobile.imei2 == target) return true;
    }
    return false;
  }

  /// The handset holding [imei], for building a "already in stock as
  /// MOB-000127" error the shopkeeper can act on.
  Mobile? findImeiOwner(String imei, {String? excludingInternalId}) {
    final target = imei.trim();
    if (target.isEmpty) return null;
    for (final mobile in getAll()) {
      if (mobile.internalId == excludingInternalId) continue;
      if (mobile.imei1 == target || mobile.imei2 == target) return mobile;
    }
    return null;
  }

  List<Mobile> getByStatus(MobileStatus status) =>
      getAll().where((m) => m.status == status).toList();

  List<Mobile> getInStock() => getByStatus(MobileStatus.inStock);

  List<Mobile> getSold() => getByStatus(MobileStatus.sold);

  /// Handsets that may be put on a bill.
  List<Mobile> getSellable() => getAll().where((m) => m.isAvailable).toList();

  /// Distinct brands present in stock, for the filter dropdown.
  List<String> getBrands() {
    final brands = getAll()
        .map((m) => m.brand.trim())
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList();
    brands.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return brands;
  }

  /// Search + filter + sort in one pass, so the stock screen does not
  /// re-walk the list once per control.
  List<Mobile> query({
    String search = '',
    MobileStatus? status,
    String? brand,
    MobileSort sort = MobileSort.newestFirst,
  }) {
    var results = getAll();

    if (search.trim().isNotEmpty) {
      results = results.where((m) => m.matches(search)).toList();
    }
    if (status != null) {
      results = results.where((m) => m.status == status).toList();
    }
    if (brand != null && brand.trim().isNotEmpty) {
      final b = brand.toLowerCase();
      results = results.where((m) => m.brand.toLowerCase() == b).toList();
    }

    switch (sort) {
      case MobileSort.newestFirst:
        results.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case MobileSort.oldestFirst:
        results.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      case MobileSort.internalIdAsc:
        results.sort((a, b) => a.internalId.compareTo(b.internalId));
      case MobileSort.internalIdDesc:
        results.sort((a, b) => b.internalId.compareTo(a.internalId));
      case MobileSort.priceHighToLow:
        results.sort((a, b) => b.sellingPrice.compareTo(a.sellingPrice));
      case MobileSort.priceLowToHigh:
        results.sort((a, b) => a.sellingPrice.compareTo(b.sellingPrice));
      case MobileSort.brandAsc:
        results.sort((a, b) {
          final byBrand =
              a.brand.toLowerCase().compareTo(b.brand.toLowerCase());
          return byBrand != 0
              ? byBrand
              : a.model.toLowerCase().compareTo(b.model.toLowerCase());
        });
    }

    return results;
  }

  // ─── Internal ID allocation ─────────────────────────────────

  /// Allocates the next unused internal ID, e.g. `MOB-000127`.
  ///
  /// Advances the stored counter and then verifies the formatted ID is
  /// genuinely free. The extra check matters after a restore, where the
  /// imported stock can contain IDs the counter has not reached yet.
  Future<String> reserveNextId() async {
    for (var attempt = 0; attempt < 1000; attempt++) {
      final sequence =
          await _hive.nextSequence(AppConstants.mobileSequenceKey);
      final candidate = IdGenerator.formatMobileId(sequence);
      if (!exists(candidate)) return candidate;
    }
    throw const DatabaseException(
      'Unable to allocate a new mobile ID. Please contact support.',
    );
  }

  /// The ID the next handset *would* get, without consuming it.
  ///
  /// The Add Mobile form shows this so the field is filled in before the
  /// user commits; the real ID is allocated on save, so abandoning the
  /// form does not burn a number.
  String peekNextId() {
    var sequence = _hive.peekSequence(AppConstants.mobileSequenceKey) + 1;
    while (exists(IdGenerator.formatMobileId(sequence))) {
      sequence++;
    }
    return IdGenerator.formatMobileId(sequence);
  }

  /// Pushes the counter past the highest ID present in the data.
  /// Called after a restore.
  Future<void> reconcileSequence() async {
    var highest = 0;
    for (final mobile in getAll()) {
      final sequence = IdGenerator.parseMobileId(mobile.internalId);
      if (sequence != null && sequence > highest) highest = sequence;
    }
    await _hive.raiseSequenceTo(AppConstants.mobileSequenceKey, highest);
  }

  // ─── Writes ─────────────────────────────────────────────────

  /// Persists a new handset.
  ///
  /// [mobile] must already carry an internal ID from [reserveNextId].
  /// Throws [DuplicateEntryException] if either IMEI is already in use.
  Future<Mobile> add(Mobile mobile, {String? performedBy}) async {
    _assertImeisFree(mobile);

    if (exists(mobile.internalId)) {
      throw DuplicateEntryException(
        'Internal ID ${mobile.internalId} already exists.',
        'internalId',
      );
    }

    await _write(mobile);
    await _log(
      mobile,
      StockTransactionType.added,
      toStatus: mobile.status,
      amount: mobile.purchasePrice,
      performedBy: performedBy,
    );
    return mobile;
  }

  /// Updates an existing handset's details.
  Future<Mobile> update(Mobile mobile, {String? performedBy}) async {
    if (!exists(mobile.internalId)) {
      throw DatabaseException(
        'Mobile ${mobile.internalId} no longer exists.',
      );
    }
    _assertImeisFree(mobile, excludingInternalId: mobile.internalId);

    final updated = mobile.copyWith(updatedAt: DateTime.now());
    await _write(updated);
    await _log(
      updated,
      StockTransactionType.edited,
      toStatus: updated.status,
      performedBy: performedBy,
    );
    return updated;
  }

  /// Changes status and writes the matching audit entry.
  ///
  /// Rejects transitions out of `sold`, other than an explicit return:
  /// a sold handset has a bill against it, and silently flipping it back
  /// to in-stock would leave the books inconsistent.
  Future<Mobile> changeStatus(
    String internalId,
    MobileStatus newStatus, {
    String? note,
    String? reservedFor,
    String? performedBy,
  }) async {
    final mobile = getById(internalId);
    if (mobile == null) {
      throw DatabaseException('Mobile $internalId was not found.');
    }
    if (mobile.status == newStatus) return mobile;

    if (mobile.status == MobileStatus.sold &&
        newStatus != MobileStatus.returned) {
      throw const DatabaseException(
        'This mobile has been sold. Record a return first to change '
        'its status.',
      );
    }

    final previous = mobile.status;
    final updated = mobile.copyWith(
      status: newStatus,
      reservedFor: newStatus == MobileStatus.reserved ? reservedFor : null,
      clearReservedFor: newStatus != MobileStatus.reserved,
      clearSoldDate: newStatus == MobileStatus.returned,
      clearSoldPrice: newStatus == MobileStatus.returned,
      updatedAt: DateTime.now(),
    );

    await _write(updated);
    await _log(
      updated,
      _typeForStatus(previous, newStatus),
      fromStatus: previous,
      toStatus: newStatus,
      note: note,
      performedBy: performedBy,
    );
    return updated;
  }

  /// Marks a handset sold against a bill. Called by the billing flow
  /// once the bill has been written.
  Future<Mobile> markSold(
    String internalId, {
    required String billNumber,
    required double soldPrice,
    String? customerName,
    String? performedBy,
  }) async {
    final mobile = getById(internalId);
    if (mobile == null) {
      throw DatabaseException('Mobile $internalId was not found.');
    }

    final previous = mobile.status;
    final updated = mobile.copyWith(
      status: MobileStatus.sold,
      soldDate: DateTime.now(),
      soldPrice: soldPrice,
      billNumber: billNumber,
      clearReservedFor: true,
      updatedAt: DateTime.now(),
    );

    await _write(updated);
    await _log(
      updated,
      StockTransactionType.sold,
      fromStatus: previous,
      toStatus: MobileStatus.sold,
      amount: soldPrice,
      billNumber: billNumber,
      note: customerName == null || customerName.trim().isEmpty
          ? null
          : 'Sold to $customerName',
      performedBy: performedBy,
    );
    return updated;
  }

  /// Records that a QR sticker was printed, so a reprint is traceable.
  Future<void> logQrPrinted(
    String internalId, {
    int copies = 1,
    String? printerName,
    String? performedBy,
  }) async {
    final mobile = getById(internalId);
    if (mobile == null) return;
    await _log(
      mobile,
      StockTransactionType.qrPrinted,
      note: [
        if (copies > 1) '$copies copies',
        if (printerName != null) 'on $printerName',
      ].join(' ').trim(),
      performedBy: performedBy,
    );
  }

  /// Removes a handset.
  ///
  /// Refuses to touch a sold handset: its bill references it, and the
  /// shop's sales history must stay intact. The UI offers this only for
  /// records created in error.
  Future<void> remove(String internalId, {String? performedBy}) async {
    final mobile = getById(internalId);
    if (mobile == null) return;

    if (mobile.status == MobileStatus.sold) {
      throw const DatabaseException(
        'A sold mobile cannot be deleted — its bill depends on it. '
        'The record is kept for your sales history.',
      );
    }

    await _log(
      mobile,
      StockTransactionType.removed,
      fromStatus: mobile.status,
      performedBy: performedBy,
    );
    await _hive.mobilesBox.delete(mobile.internalId);
  }

  /// Restores a batch of handsets verbatim, bypassing the audit log.
  /// Used by Restore, which brings its own transaction history.
  Future<void> restoreAll(List<Mobile> mobiles) async {
    final box = _hive.mobilesBox;
    for (final mobile in mobiles) {
      await box.put(mobile.internalId, mobile.toJson());
    }
    await reconcileSequence();
  }

  // ─── Stock transactions ─────────────────────────────────────

  List<StockTransaction> getTransactions({
    String? mobileInternalId,
    int? limit,
  }) {
    final box = _hive.stockTxBox;
    final out = <StockTransaction>[];
    for (final key in box.keys) {
      if (!HiveService.isEntityKey(key)) continue;
      final raw = box.get(key);
      if (raw is! Map) continue;
      try {
        final tx = StockTransaction.fromJson(Map<String, dynamic>.from(raw));
        if (mobileInternalId != null &&
            tx.mobileInternalId != mobileInternalId) {
          continue;
        }
        out.add(tx);
      } catch (_) {
        continue;
      }
    }
    out.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    if (limit != null && out.length > limit) return out.sublist(0, limit);
    return out;
  }

  Future<void> addTransaction(StockTransaction tx) =>
      _hive.stockTxBox.put(tx.id, tx.toJson());

  Future<void> restoreTransactions(List<StockTransaction> transactions) async {
    final box = _hive.stockTxBox;
    for (final tx in transactions) {
      await box.put(tx.id, tx.toJson());
    }
  }

  // ─── Internals ──────────────────────────────────────────────

  Future<void> _write(Mobile mobile) async {
    try {
      await _hive.mobilesBox.put(mobile.internalId, mobile.toJson());
    } catch (e) {
      throw DatabaseException(
        'Unable to save mobile. Please try again.',
        e,
      );
    }
  }

  void _assertImeisFree(Mobile mobile, {String? excludingInternalId}) {
    final owner1 = findImeiOwner(
      mobile.imei1,
      excludingInternalId: excludingInternalId,
    );
    if (owner1 != null) {
      throw DuplicateEntryException(
        'IMEI already exists in stock as ${owner1.internalId} '
        '(${owner1.shortName}).',
        'imei1',
      );
    }

    final imei2 = mobile.imei2?.trim();
    if (imei2 != null && imei2.isNotEmpty) {
      if (imei2 == mobile.imei1.trim()) {
        throw const DuplicateEntryException(
          'IMEI 2 must be different from IMEI 1.',
          'imei2',
        );
      }
      final owner2 =
          findImeiOwner(imei2, excludingInternalId: excludingInternalId);
      if (owner2 != null) {
        throw DuplicateEntryException(
          'IMEI 2 already exists in stock as ${owner2.internalId} '
          '(${owner2.shortName}).',
          'imei2',
        );
      }
    }
  }

  Future<void> _log(
    Mobile mobile,
    StockTransactionType type, {
    MobileStatus? fromStatus,
    MobileStatus? toStatus,
    double? amount,
    String? billNumber,
    String? note,
    String? performedBy,
  }) async {
    final tx = StockTransaction(
      id: IdGenerator.uuid(),
      mobileInternalId: mobile.internalId,
      type: type,
      deviceName: mobile.shortName,
      fromStatus: fromStatus,
      toStatus: toStatus,
      amount: amount,
      billNumber: billNumber,
      note: note == null || note.trim().isEmpty ? null : note.trim(),
      performedBy: performedBy,
    );
    await addTransaction(tx);
  }

  static StockTransactionType _typeForStatus(
    MobileStatus from,
    MobileStatus to,
  ) =>
      switch (to) {
        MobileStatus.reserved => StockTransactionType.reserved,
        MobileStatus.sold => StockTransactionType.sold,
        MobileStatus.returned => StockTransactionType.returned,
        MobileStatus.service => StockTransactionType.sentToService,
        MobileStatus.inStock => from == MobileStatus.service
            ? StockTransactionType.backFromService
            : from == MobileStatus.reserved
                ? StockTransactionType.unreserved
                : StockTransactionType.edited,
      };
}
