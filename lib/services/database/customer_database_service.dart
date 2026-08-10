import '../../models/customer.dart';
import '../../utils/id_generator.dart';
import 'hive_service.dart';

/// Customer persistence.
class CustomerDatabaseService {
  static final CustomerDatabaseService _instance =
      CustomerDatabaseService._internal();
  factory CustomerDatabaseService() => _instance;
  CustomerDatabaseService._internal();

  final HiveService _hive = HiveService();

  // ─── Reads ──────────────────────────────────────────────────

  List<Customer> getAll() {
    final box = _hive.customersBox;
    final out = <Customer>[];
    for (final key in box.keys) {
      if (!HiveService.isEntityKey(key)) continue;
      final raw = box.get(key);
      if (raw is! Map) continue;
      try {
        out.add(Customer.fromJson(Map<String, dynamic>.from(raw)));
      } catch (_) {
        continue;
      }
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  Customer? getById(String? id) {
    if (id == null || id.trim().isEmpty) return null;
    final raw = _hive.customersBox.get(id);
    if (raw is! Map) return null;
    try {
      return Customer.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  /// Looks a customer up by phone number, ignoring spaces and separators.
  ///
  /// Billing uses this so a returning customer typed in by phone is
  /// linked to their existing record instead of creating a duplicate.
  Customer? getByPhone(String phone) {
    final target = _digits(phone);
    if (target.isEmpty) return null;
    for (final customer in getAll()) {
      if (_digits(customer.phone) == target) return customer;
    }
    return null;
  }

  List<Customer> search(String query) {
    if (query.trim().isEmpty) return getAll();
    return getAll().where((c) => c.matches(query)).toList();
  }

  /// Highest-spending customers, for the admin sales analysis.
  List<Customer> topBySpend({int limit = 10}) {
    final all = getAll()
      ..sort((a, b) => b.totalPurchases.compareTo(a.totalPurchases));
    return all.length <= limit ? all : all.sublist(0, limit);
  }

  int get count => getAll().length;

  // ─── Writes ─────────────────────────────────────────────────

  /// Creates a customer, allocating an id when the caller did not.
  Future<Customer> add(Customer customer) async {
    final withId = customer.id.trim().isEmpty
        ? Customer(
            id: IdGenerator.uuid(),
            name: customer.name,
            phone: customer.phone,
            email: customer.email,
            address: customer.address,
            notes: customer.notes,
          )
        : customer;

    await _write(withId);
    return withId;
  }

  Future<Customer> update(Customer customer) async {
    await _write(customer);
    return customer;
  }

  /// Finds a customer by phone, or creates one.
  ///
  /// Lets the billing screen accept a walk-in's name and number without
  /// forcing staff to visit the customer screen first.
  Future<Customer> findOrCreate({
    required String name,
    required String phone,
    String email = '',
    String address = '',
  }) async {
    final existing = getByPhone(phone);
    if (existing != null) {
      // Fill in a name we did not have before, but never overwrite one.
      if (existing.name.trim().isEmpty && name.trim().isNotEmpty) {
        return update(existing.copyWith(name: name.trim()));
      }
      return existing;
    }
    return add(
      Customer(
        id: '',
        name: name.trim(),
        phone: phone.trim(),
        email: email.trim(),
        address: address.trim(),
      ),
    );
  }

  /// Applies a completed sale to a customer's running totals.
  Future<void> recordPurchase(String customerId, double amount) async {
    final customer = getById(customerId);
    if (customer == null) return;
    await _write(
      customer.copyWith(
        totalPurchases: customer.totalPurchases + amount,
        purchaseCount: customer.purchaseCount + 1,
        lastPurchaseAt: DateTime.now(),
      ),
    );
  }

  /// Deletes a customer. Their bills are left untouched — the bill keeps
  /// the name and phone it was printed with, so sales history survives.
  Future<void> remove(String id) => _hive.customersBox.delete(id);

  Future<void> restoreAll(List<Customer> customers) async {
    final box = _hive.customersBox;
    for (final customer in customers) {
      await box.put(customer.id, customer.toJson());
    }
  }

  // ─── Internals ──────────────────────────────────────────────

  Future<void> _write(Customer customer) async {
    try {
      await _hive.customersBox.put(customer.id, customer.toJson());
    } catch (e) {
      throw DatabaseException(
        'Unable to save the customer. Please try again.',
        e,
      );
    }
  }

  static String _digits(String value) =>
      value.replaceAll(RegExp(r'\D'), '');
}
