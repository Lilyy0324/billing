import '../../utils/constants.dart';
import '../../utils/id_generator.dart';
import '../database/bill_database_service.dart';
import '../database/hive_service.dart';

/// Allocates bill numbers.
///
/// Backed by a stored counter rather than `bills.length + 1`, which is
/// how the original billing app did it. Counting rows breaks the moment a
/// bill is deleted: the next sale reuses a number that is already printed
/// on a customer's receipt. A monotonic counter cannot do that.
class BillNumberService {
  static final BillNumberService _instance = BillNumberService._internal();
  factory BillNumberService() => _instance;
  BillNumberService._internal();

  final HiveService _hive = HiveService();
  final BillDatabaseService _bills = BillDatabaseService();

  /// Allocates the next unused bill number, e.g. `INV-000045`.
  ///
  /// Verifies the formatted number is actually free before returning it,
  /// which matters after a restore where imported bills can sit above the
  /// counter.
  Future<String> next() async {
    for (var attempt = 0; attempt < 1000; attempt++) {
      final sequence =
          await _hive.nextSequence(AppConstants.billSequenceKey);
      final candidate = IdGenerator.formatBillNumber(sequence);
      if (_bills.getByNumber(candidate) == null) return candidate;
    }
    throw const DatabaseException(
      'Unable to allocate a bill number. Please contact support.',
    );
  }

  /// The number the next bill would get, without consuming it.
  ///
  /// The billing screen shows this while the bill is being built; the
  /// real number is allocated on save, so an abandoned bill does not
  /// leave a gap in the sequence.
  String peek() {
    var sequence = _hive.peekSequence(AppConstants.billSequenceKey) + 1;
    while (_bills.getByNumber(IdGenerator.formatBillNumber(sequence)) !=
        null) {
      sequence++;
    }
    return IdGenerator.formatBillNumber(sequence);
  }

  /// Pushes the counter past the highest bill number in the data.
  /// Called after a restore.
  Future<void> reconcile() async {
    var highest = 0;
    for (final bill in _bills.getAll()) {
      final sequence = IdGenerator.parseBillNumber(bill.billNumber);
      if (sequence != null && sequence > highest) highest = sequence;
    }
    await _hive.raiseSequenceTo(AppConstants.billSequenceKey, highest);
  }
}
