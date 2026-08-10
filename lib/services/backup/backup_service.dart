import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../models/bill.dart';
import '../../models/customer.dart';
import '../../models/mobile.dart';
import '../../models/stock_transaction.dart';
import '../../utils/constants.dart';
import '../../utils/date_utils.dart';
import '../billing/bill_number_service.dart';
import '../database/bill_database_service.dart';
import '../database/customer_database_service.dart';
import '../database/hive_service.dart';
import '../database/mobile_database_service.dart';

/// What a backup file contains, read without importing it.
///
/// The restore screen shows this so the user can confirm they picked the
/// right file *before* anything on disk is touched.
class BackupManifest {
  final String appVersion;
  final int schemaVersion;
  final DateTime createdAt;
  final int mobileCount;
  final int billCount;
  final int customerCount;
  final int transactionCount;
  final String filePath;
  final int fileSizeBytes;

  const BackupManifest({
    required this.appVersion,
    required this.schemaVersion,
    required this.createdAt,
    required this.mobileCount,
    required this.billCount,
    required this.customerCount,
    required this.transactionCount,
    required this.filePath,
    required this.fileSizeBytes,
  });

  String get fileName => p.basename(filePath);

  String get sizeLabel {
    if (fileSizeBytes < 1024) return '$fileSizeBytes B';
    if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// True when the file was written by a newer app version than this one.
  bool get isFromNewerVersion => schemaVersion > AppConstants.schemaVersion;
}

/// Result of a completed backup or restore.
class BackupResult {
  final bool success;
  final String message;
  final String? filePath;
  final int mobileCount;
  final int billCount;
  final int customerCount;

  const BackupResult({
    required this.success,
    required this.message,
    this.filePath,
    this.mobileCount = 0,
    this.billCount = 0,
    this.customerCount = 0,
  });
}

class BackupException implements Exception {
  final String message;
  final Object? cause;

  const BackupException(this.message, [this.cause]);

  @override
  String toString() => message;
}

/// Local backup and restore.
///
/// The whole database is written to a single readable JSON file in a
/// folder the user chooses. No internet, no account, no cloud — which is
/// precisely why backup matters here: if this machine's disk dies and
/// nobody took a copy, the shop's entire history is gone.
///
/// Two safety rules are enforced:
///
///  * A backup **never overwrites** an existing file. Filenames carry a
///    timestamp, and a collision gets a numeric suffix rather than
///    clobbering yesterday's copy.
///  * A restore **never silently replaces** live data. The caller must
///    inspect the manifest, confirm with the user, and then pass
///    `confirmed: true`. A safety copy of the current data is written
///    first, so a restore of the wrong file is recoverable.
class BackupService {
  static final BackupService _instance = BackupService._internal();
  factory BackupService() => _instance;
  BackupService._internal();

  final HiveService _hive = HiveService();
  final MobileDatabaseService _mobiles = MobileDatabaseService();
  final BillDatabaseService _bills = BillDatabaseService();
  final CustomerDatabaseService _customers = CustomerDatabaseService();
  final BillNumberService _billNumbers = BillNumberService();

  static const String fileExtension = 'msmbak';
  static const String _formatMarker = 'mobile-shop-manager-backup';

  // ─── Backup ─────────────────────────────────────────────────

  /// Writes a backup into [directoryPath].
  ///
  /// Returns the result with the path actually written, which may differ
  /// from the expected name if a file of that name already existed.
  Future<BackupResult> backupTo(String directoryPath) async {
    try {
      final directory = Directory(directoryPath);
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }

      final payload = _buildPayload();
      final file = await _uniqueFile(directoryPath, _defaultFileName());

      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(payload),
        flush: true,
      );

      return BackupResult(
        success: true,
        message: 'Backup saved to ${file.path}',
        filePath: file.path,
        mobileCount: (payload['mobiles'] as List).length,
        billCount: (payload['bills'] as List).length,
        customerCount: (payload['customers'] as List).length,
      );
    } on BackupException {
      rethrow;
    } catch (e) {
      throw BackupException(
        'Unable to write the backup file. Check that you have permission '
        'to write to the selected folder and that there is enough disk '
        'space.',
        e,
      );
    }
  }

  Map<String, dynamic> _buildPayload() {
    final mobiles = _mobiles.getAll();
    final bills = _bills.getAll();
    final customers = _customers.getAll();
    final transactions = _mobiles.getTransactions();

    // The staff session is deliberately excluded: restoring a backup
    // should not restore whoever happened to be logged in when it was
    // taken. The admin credential *is* included, so a restored machine
    // does not silently fall back to a fresh generated password.
    final settings = Map<String, dynamic>.from(_hive.exportSettings())
      ..remove(AppConstants.isLoggedIn)
      ..remove(AppConstants.userEmail)
      ..remove(AppConstants.userName);

    return {
      'format': _formatMarker,
      'appVersion': AppConstants.appVersion,
      'schemaVersion': AppConstants.schemaVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'counts': {
        'mobiles': mobiles.length,
        'bills': bills.length,
        'customers': customers.length,
        'transactions': transactions.length,
      },
      'mobiles': mobiles.map((m) => m.toJson()).toList(),
      'bills': bills.map((b) => b.toJson()).toList(),
      'customers': customers.map((c) => c.toJson()).toList(),
      'transactions': transactions.map((t) => t.toJson()).toList(),
      'settings': settings,
      'admin': _hive.adminBox.get(AppConstants.adminRecordKey),
    };
  }

  String _defaultFileName() =>
      'mobile-shop-backup_${AppDateUtils.fileStamp(DateTime.now())}'
      '.$fileExtension';

  /// Returns a file that does not yet exist, appending `(2)`, `(3)` … if
  /// needed. Never returns a path that would overwrite existing data.
  Future<File> _uniqueFile(String directory, String fileName) async {
    final base = p.basenameWithoutExtension(fileName);
    final extension = p.extension(fileName);

    var candidate = File(p.join(directory, fileName));
    var counter = 2;
    while (await candidate.exists()) {
      candidate = File(
        p.join(directory, '$base ($counter)$extension'),
      );
      counter++;
    }
    return candidate;
  }

  // ─── Inspect ────────────────────────────────────────────────

  /// Reads a backup's manifest without changing anything.
  ///
  /// Always call this and show the result before [restoreFrom].
  Future<BackupManifest> inspect(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const BackupException('That backup file could not be found.');
    }

    late final Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) throw const FormatException();
      payload = Map<String, dynamic>.from(decoded);
    } catch (e) {
      throw BackupException(
        'That file is not a valid backup, or it has been damaged.',
        e,
      );
    }

    if (payload['format'] != _formatMarker) {
      throw const BackupException(
        'That file was not created by this application.',
      );
    }

    final counts = (payload['counts'] as Map?)?.cast<String, dynamic>() ?? {};
    int count(String key, String listKey) =>
        (counts[key] as num?)?.toInt() ??
        ((payload[listKey] as List?)?.length ?? 0);

    return BackupManifest(
      appVersion: payload['appVersion'] as String? ?? 'unknown',
      schemaVersion: (payload['schemaVersion'] as num?)?.toInt() ?? 1,
      createdAt:
          DateTime.tryParse(payload['createdAt'] as String? ?? '') ??
              (await file.lastModified()),
      mobileCount: count('mobiles', 'mobiles'),
      billCount: count('bills', 'bills'),
      customerCount: count('customers', 'customers'),
      transactionCount: count('transactions', 'transactions'),
      filePath: filePath,
      fileSizeBytes: await file.length(),
    );
  }

  // ─── Restore ────────────────────────────────────────────────

  /// Restores a backup over the current data.
  ///
  /// [confirmed] must be `true`. It exists so a restore cannot happen as
  /// a side effect of picking a file — the caller has to have shown the
  /// manifest and got an explicit yes.
  ///
  /// When [replaceExisting] is true the current business data is cleared
  /// first; otherwise the backup is merged in, and records already
  /// present keep the backup's version.
  ///
  /// A safety copy of the current data is written to [safetyCopyDirectory]
  /// (or the backup file's own folder) before anything is touched.
  Future<BackupResult> restoreFrom(
    String filePath, {
    required bool confirmed,
    bool replaceExisting = true,
    String? safetyCopyDirectory,
  }) async {
    if (!confirmed) {
      throw const BackupException(
        'Restore was not confirmed. No data has been changed.',
      );
    }

    final manifest = await inspect(filePath);
    if (manifest.isFromNewerVersion) {
      throw const BackupException(
        'That backup was created by a newer version of this application '
        'and cannot be restored here. Please update first.',
      );
    }

    final payload = Map<String, dynamic>.from(
      jsonDecode(await File(filePath).readAsString()) as Map,
    );

    // Parse everything before writing anything: a malformed backup should
    // fail with the existing data untouched, not half-applied.
    final mobiles = _parseList(
      payload['mobiles'],
      Mobile.fromJson,
      'mobiles',
    );
    final bills = _parseList(payload['bills'], Bill.fromJson, 'bills');
    final customers =
        _parseList(payload['customers'], Customer.fromJson, 'customers');
    final transactions = _parseList(
      payload['transactions'],
      StockTransaction.fromJson,
      'stock history',
    );

    // Safety copy of what is about to be replaced.
    String? safetyPath;
    if (replaceExisting) {
      try {
        final target =
            safetyCopyDirectory ?? p.dirname(filePath);
        final before = await backupTo(target);
        safetyPath = before.filePath;
      } catch (_) {
        // A failed safety copy must not block a restore the user has
        // already confirmed — but it is reported back to them.
        safetyPath = null;
      }
    }

    try {
      if (replaceExisting) {
        await _hive.clearBusinessData();
      }

      await _mobiles.restoreAll(mobiles);
      await _bills.restoreAll(bills);
      await _customers.restoreAll(customers);
      await _mobiles.restoreTransactions(transactions);

      final settings = payload['settings'];
      if (settings is Map) {
        await _hive.importSettings(Map<String, dynamic>.from(settings));
      }

      final admin = payload['admin'];
      if (admin is Map) {
        await _hive.adminBox.put(
          AppConstants.adminRecordKey,
          Map<String, dynamic>.from(admin),
        );
      }

      // Imported records can sit above the restored counters, so push
      // both sequences past the highest value actually present.
      await _mobiles.reconcileSequence();
      await _billNumbers.reconcile();

      return BackupResult(
        success: true,
        message: [
          'Restored ${mobiles.length} mobiles, ${bills.length} bills and '
              '${customers.length} customers.',
          if (safetyPath != null)
            'A copy of your previous data was saved to $safetyPath',
          if (replaceExisting && safetyPath == null)
            'Note: a safety copy of your previous data could not be '
                'written.',
        ].join(' '),
        filePath: filePath,
        mobileCount: mobiles.length,
        billCount: bills.length,
        customerCount: customers.length,
      );
    } catch (e) {
      throw BackupException(
        'The restore failed partway through. '
        '${safetyPath != null ? 'Your previous data was saved to '
            '$safetyPath and can be restored from there.' : ''}'
            .trim(),
        e,
      );
    }
  }

  List<T> _parseList<T>(
    dynamic raw,
    T Function(Map<String, dynamic>) parse,
    String label,
  ) {
    if (raw == null) return <T>[];
    if (raw is! List) {
      throw BackupException(
        'The backup file\'s $label section is damaged.',
      );
    }
    try {
      return raw
          .whereType<Map>()
          .map((e) => parse(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      throw BackupException(
        'The backup file\'s $label section could not be read.',
        e,
      );
    }
  }

  /// Suggested default backup folder: `Documents\Mobile Shop Backups`.
  Future<String> defaultBackupDirectory(String documentsPath) async {
    final directory =
        Directory(p.join(documentsPath, 'Mobile Shop Backups'));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory.path;
  }

  /// Existing backups in a folder, newest first — lets the restore screen
  /// offer recent files instead of making the user hunt for one.
  Future<List<FileSystemEntity>> listBackups(String directoryPath) async {
    final directory = Directory(directoryPath);
    if (!await directory.exists()) return const [];

    final files = await directory
        .list()
        .where((e) => e is File && e.path.endsWith('.$fileExtension'))
        .toList();

    files.sort((a, b) {
      final aTime = (a as File).lastModifiedSync();
      final bTime = (b as File).lastModifiedSync();
      return bTime.compareTo(aTime);
    });
    return files;
  }
}
