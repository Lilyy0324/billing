import 'package:flutter/material.dart';

import '../models/bill.dart';
import '../models/customer.dart';
import '../services/database/bill_database_service.dart';
import '../services/database/customer_database_service.dart';
import '../utils/validators.dart';

/// Customer directory state.
class CustomerProvider extends ChangeNotifier {
  final CustomerDatabaseService _db = CustomerDatabaseService();
  final BillDatabaseService _bills = BillDatabaseService();

  List<Customer> _all = [];
  String _search = '';
  bool _isLoading = false;
  String? _lastError;

  List<Customer> get customers => _search.trim().isEmpty
      ? _all
      : _all.where((c) => c.matches(_search)).toList();

  List<Customer> get allCustomers => _all;
  String get search => _search;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;
  int get count => _all.length;
  bool get isEmpty => _all.isEmpty;

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      _all = _db.getAll();
      _lastError = null;
    } catch (_) {
      _lastError = 'Unable to load customers.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSearch(String query) {
    _search = query;
    notifyListeners();
  }

  Customer? getById(String? id) => _db.getById(id);
  Customer? getByPhone(String phone) => _db.getByPhone(phone);

  /// Bills for a customer, newest first — the purchase history shown on
  /// the customer details screen.
  List<Bill> historyFor(String customerId) =>
      _bills.getByCustomer(customerId);

  /// Handsets a customer has bought, flattened across their bills.
  List<BillItem> purchasedItems(String customerId) => [
        for (final bill in historyFor(customerId)) ...bill.items,
      ];

  String? validateName(String? value) => Validators.name(value);
  String? validatePhone(String? value) => Validators.phone(value);
  String? validateEmail(String? value) => Validators.email(value);

  Future<Customer> addCustomer(Customer customer) async {
    final saved = await _db.add(customer);
    await load();
    return saved;
  }

  Future<Customer> updateCustomer(Customer customer) async {
    final saved = await _db.update(customer);
    await load();
    return saved;
  }

  /// Links a walk-in to an existing record by phone, or creates one.
  Future<Customer> findOrCreate({
    required String name,
    required String phone,
    String email = '',
    String address = '',
  }) async {
    final saved = await _db.findOrCreate(
      name: name,
      phone: phone,
      email: email,
      address: address,
    );
    await load();
    return saved;
  }

  /// Deletes a customer. Their bills keep the name and phone they were
  /// printed with, so sales history is unaffected.
  Future<void> deleteCustomer(String id) async {
    await _db.remove(id);
    await load();
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }
}
