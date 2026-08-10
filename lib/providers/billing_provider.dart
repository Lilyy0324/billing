import 'package:flutter/material.dart';

import '../models/bill.dart';
import '../models/mobile.dart';
import '../services/billing/bill_calculation_service.dart';
import '../services/billing/bill_number_service.dart';
import '../services/database/bill_database_service.dart';
import '../services/database/customer_database_service.dart';
import '../services/database/mobile_database_service.dart';
import '../utils/id_generator.dart';

/// Why an attempt to add a handset to the bill was refused.
class AddToBillResult {
  final bool added;
  final String? message;

  /// True when the handset is reserved: the caller should confirm with
  /// the user and may then call `addMobile(force: true)`.
  final bool needsConfirmation;

  final Mobile? mobile;

  const AddToBillResult._({
    required this.added,
    this.message,
    this.needsConfirmation = false,
    this.mobile,
  });

  factory AddToBillResult.success(Mobile mobile) =>
      AddToBillResult._(added: true, mobile: mobile);

  factory AddToBillResult.rejected(String message) =>
      AddToBillResult._(added: false, message: message);

  factory AddToBillResult.confirm(Mobile mobile, String message) =>
      AddToBillResult._(
        added: false,
        message: message,
        needsConfirmation: true,
        mobile: mobile,
      );
}

/// The bill currently being built, plus saved bill history.
///
/// Checkout is a multi-step sequence — allocate a number, write the bill,
/// mark each handset sold, update the customer — and it lives here rather
/// than in a screen so it runs identically however the sale was started.
class BillingProvider extends ChangeNotifier {
  final BillDatabaseService _bills = BillDatabaseService();
  final MobileDatabaseService _mobiles = MobileDatabaseService();
  final CustomerDatabaseService _customers = CustomerDatabaseService();
  final BillNumberService _billNumbers = BillNumberService();
  final BillCalculationService _calculator = const BillCalculationService();

  // ─── Current bill ───────────────────────────────────────────

  final List<BillItem> _items = [];
  String _customerId = '';
  String _customerName = '';
  String _customerPhone = '';
  double _billDiscount = 0;
  double _taxPercentage = 0;
  String _paymentMethod = 'Cash';
  double? _amountPaid;
  String? _notes;
  bool _roundToWholeRupee = true;

  // ─── History ────────────────────────────────────────────────

  List<Bill> _history = [];
  String _historySearch = '';
  bool _isLoading = false;
  bool _isSaving = false;
  String? _lastError;

  // ─── Current-bill getters ───────────────────────────────────

  List<BillItem> get items => List.unmodifiable(_items);
  bool get hasItems => _items.isNotEmpty;
  int get itemCount => _items.length;

  String get customerId => _customerId;
  String get customerName => _customerName;
  String get customerPhone => _customerPhone;
  double get billDiscount => _billDiscount;
  double get taxPercentage => _taxPercentage;
  String get paymentMethod => _paymentMethod;
  String? get notes => _notes;
  bool get roundToWholeRupee => _roundToWholeRupee;

  /// All computed amounts for the current bill.
  BillTotals get totals => _calculator.calculate(
        items: _items,
        billDiscount: _billDiscount,
        taxPercentage: _taxPercentage,
        roundToWholeRupee: _roundToWholeRupee,
      );

  double get grandTotal => totals.grandTotal;
  double get subtotal => totals.subtotal;

  double get amountPaid => _amountPaid ?? grandTotal;
  double get balanceDue => _calculator.balanceDue(grandTotal, amountPaid);
  double get changeDue => _calculator.changeDue(grandTotal, amountPaid);
  bool get isFullyPaid => balanceDue <= 0.01;

  /// The number this bill will be given, shown while it is being built.
  String get previewBillNumber => _billNumbers.peek();

  bool get isSaving => _isSaving;
  String? get lastError => _lastError;

  // ─── History getters ────────────────────────────────────────

  List<Bill> get bills => _historySearch.trim().isEmpty
      ? _history
      : _history.where((b) => b.matches(_historySearch)).toList();

  List<Bill> get allBills => _history;
  String get historySearch => _historySearch;
  bool get isLoading => _isLoading;

  int get totalBills => _history.length;
  double get todayRevenue => _bills.todayRevenue();
  int get todayBillCount => _bills.todayCount();
  int get todayUnitsSold => _bills.todayUnitsSold();

  List<Bill> recentBills({int limit = 5}) => _bills.getRecent(limit: limit);

  // ─── Loading ────────────────────────────────────────────────

  Future<void> loadBills() async {
    _isLoading = true;
    notifyListeners();
    try {
      _history = _bills.getAll();
      _lastError = null;
    } catch (_) {
      _lastError = 'Unable to load bill history.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void searchBills(String query) {
    _historySearch = query;
    notifyListeners();
  }

  Bill? getBillById(String id) => _bills.getById(id);
  Bill? getBillByNumber(String number) => _bills.getByNumber(number);
  Bill? getBillForMobile(String internalId) =>
      _bills.getByMobileId(internalId);
  List<Bill> getBillsForCustomer(String customerId) =>
      _bills.getByCustomer(customerId);

  // ─── Building the bill ──────────────────────────────────────

  /// Adds a handset to the current bill.
  ///
  /// Enforces the rules a scan has to satisfy: the handset must exist,
  /// must not already be sold or in service, and must not already be on
  /// this bill. A reserved handset returns `needsConfirmation` so the
  /// screen can ask before overriding someone else's hold.
  AddToBillResult addMobile(Mobile mobile, {bool force = false}) {
    if (_items.any((i) => i.mobileInternalId == mobile.internalId)) {
      return AddToBillResult.rejected(
        '${mobile.internalId} is already on this bill.',
      );
    }

    switch (mobile.status) {
      case MobileStatus.sold:
        return AddToBillResult.rejected(
          'This mobile has already been sold.',
        );
      case MobileStatus.service:
        return AddToBillResult.rejected(
          'Mobile currently unavailable — it is marked as in service.',
        );
      case MobileStatus.reserved:
        if (!force) {
          final holder = (mobile.reservedFor ?? '').trim();
          return AddToBillResult.confirm(
            mobile,
            holder.isEmpty
                ? '${mobile.internalId} is reserved. Sell it anyway?'
                : '${mobile.internalId} is reserved for $holder. '
                    'Sell it anyway?',
          );
        }
      case MobileStatus.inStock:
      case MobileStatus.returned:
        break;
    }

    _items.add(BillItem.fromMobile(mobile));
    notifyListeners();
    return AddToBillResult.success(mobile);
  }

  /// Resolves a scanned code and adds the handset in one step.
  AddToBillResult addByScan(String rawValue, {bool force = false}) {
    final mobile = _mobiles.findByScan(rawValue);
    if (mobile == null) {
      return AddToBillResult.rejected('No mobile found for this QR.');
    }
    return addMobile(mobile, force: force);
  }

  void removeItem(String internalId) {
    _items.removeWhere((i) => i.mobileInternalId == internalId);
    notifyListeners();
  }

  /// Applies a discount to one handset, clamped to its price.
  void setLineDiscount(String internalId, double discount) {
    final index =
        _items.indexWhere((i) => i.mobileInternalId == internalId);
    if (index == -1) return;

    final item = _items[index];
    _items[index] = item.copyWith(
      lineDiscount: discount.clamp(0, item.price).toDouble(),
    );
    notifyListeners();
  }

  void setCustomer({
    String? id,
    String? name,
    String? phone,
  }) {
    if (id != null) _customerId = id;
    if (name != null) _customerName = name;
    if (phone != null) _customerPhone = phone;
    notifyListeners();
  }

  void clearCustomer() {
    _customerId = '';
    _customerName = '';
    _customerPhone = '';
    notifyListeners();
  }

  void setBillDiscount(double value) {
    _billDiscount = value < 0 ? 0 : value;
    notifyListeners();
  }

  /// Sets the bill discount from a percentage of the subtotal.
  void setBillDiscountPercentage(double percentage) {
    _billDiscount =
        _calculator.discountFromPercentage(totals.subtotal, percentage);
    notifyListeners();
  }

  void setTaxPercentage(double value) {
    _taxPercentage = value.clamp(0, 100).toDouble();
    notifyListeners();
  }

  void setPaymentMethod(String method) {
    _paymentMethod = method;
    notifyListeners();
  }

  /// Sets how much the customer actually handed over. Pass `null` to go
  /// back to "paid in full".
  void setAmountPaid(double? value) {
    _amountPaid = value;
    notifyListeners();
  }

  void setNotes(String? value) {
    _notes = value?.trim().isEmpty ?? true ? null : value!.trim();
    notifyListeners();
  }

  void setRoundToWholeRupee(bool value) {
    _roundToWholeRupee = value;
    notifyListeners();
  }

  /// Discards the bill in progress.
  void clearCurrentBill() {
    _items.clear();
    _customerId = '';
    _customerName = '';
    _customerPhone = '';
    _billDiscount = 0;
    _taxPercentage = 0;
    _paymentMethod = 'Cash';
    _amountPaid = null;
    _notes = null;
    _lastError = null;
    notifyListeners();
  }

  // ─── Checkout ───────────────────────────────────────────────

  /// Completes the sale.
  ///
  /// Sequence, in this order for a reason:
  ///
  ///  1. Re-check every handset is still sellable. The bill may have sat
  ///     on screen while another terminal — or the same user in another
  ///     window — sold one of them.
  ///  2. Allocate the bill number.
  ///  3. Write the bill. This is the record of what was charged, so it
  ///     lands before anything else.
  ///  4. Mark each handset sold, against that bill number.
  ///  5. Update the customer's running totals.
  ///
  /// If step 4 or 5 fails the bill still exists and can be reprinted;
  /// losing a stock flag is recoverable, losing the sale record is not.
  ///
  /// Returns the saved bill, or `null` with [lastError] set.
  Future<Bill?> completeSale({String? performedBy}) async {
    if (_items.isEmpty) {
      _lastError = 'Add at least one mobile to the bill.';
      notifyListeners();
      return null;
    }

    _isSaving = true;
    _lastError = null;
    notifyListeners();

    try {
      // 1. Revalidate.
      for (final item in _items) {
        final current = _mobiles.getById(item.mobileInternalId);
        if (current == null) {
          _lastError = '${item.mobileInternalId} is no longer in stock.';
          return null;
        }
        if (current.status == MobileStatus.sold) {
          _lastError =
              '${item.mobileInternalId} has already been sold. '
              'Remove it from the bill.';
          return null;
        }
      }

      final computed = totals;

      // 2 & 3.
      final billNumber = await _billNumbers.next();
      final bill = Bill(
        id: IdGenerator.uuid(),
        billNumber: billNumber,
        dateTime: DateTime.now(),
        customerId: _customerId,
        customerName: _customerName.trim(),
        customerPhone: _customerPhone.trim(),
        items: List<BillItem>.from(_items),
        discount: computed.billDiscount,
        taxPercentage: computed.taxPercentage,
        grandTotal: computed.grandTotal,
        paymentMethod: _paymentMethod,
        amountPaid: _amountPaid ?? computed.grandTotal,
        notes: _notes,
      );

      await _bills.save(bill);

      // 4. Mark each handset sold at what it actually fetched. The
      // bill-level discount is spread across the handsets in proportion
      // to price, so per-handset profit reporting stays honest on a
      // multi-item bill.
      final grossOfLines =
          _items.fold(0.0, (sum, item) => sum + item.total);

      for (final item in _items) {
        final share = grossOfLines <= 0
            ? 0.0
            : (item.total / grossOfLines) * computed.billDiscount;
        await _mobiles.markSold(
          item.mobileInternalId,
          billNumber: billNumber,
          soldPrice: BillCalculationService.round2(item.total - share),
          customerName: bill.customerName,
          performedBy: performedBy,
        );
      }

      // 5.
      if (_customerId.isNotEmpty) {
        await _customers.recordPurchase(_customerId, bill.grandTotal);
      }

      clearCurrentBill();
      await loadBills();
      return bill;
    } catch (e) {
      _lastError = e is Exception
          ? e.toString()
          : 'Unable to complete the sale. Please try again.';
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Deletes a bill. Guarded by an admin confirmation in the UI.
  Future<void> deleteBill(String id) async {
    await _bills.remove(id);
    await loadBills();
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }
}
