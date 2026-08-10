import 'dart:io';

import 'package:printing/printing.dart';

/// Raised when a print job cannot be started.
///
/// [message] is written for the shopkeeper, not the developer, and is
/// what the UI shows verbatim.
class PrinterException implements Exception {
  final String message;
  final Object? cause;

  const PrinterException(this.message, [this.cause]);

  /// No printer has been chosen in Settings yet.
  const PrinterException.notSelected(String role)
      : message = 'Please select a $role printer in Settings.',
        cause = null;

  /// A printer was chosen, but Windows no longer reports it — it was
  /// renamed, removed, or is switched off.
  PrinterException.unavailable(String name)
      : message = 'Selected printer is not available: "$name". '
            'Check that it is switched on and connected, then refresh '
            'the printer list in Settings.',
        cause = null;

  @override
  String toString() => message;
}

/// Discovers the printers installed on the machine.
///
/// The shop's hardware happens to be a TVS T-650 Plus for labels and a
/// TVS CHAMP RP STAR for receipts, but **no printer name is hard-coded
/// anywhere**. This service asks the operating system what is installed
/// and the user picks from that list, so replacing either printer is a
/// settings change.
///
/// Printers are stored by name rather than by the platform `url`,
/// because the name is what the user recognises and what survives a
/// driver reinstall.
class PrinterDiscoveryService {
  static final PrinterDiscoveryService _instance =
      PrinterDiscoveryService._internal();
  factory PrinterDiscoveryService() => _instance;
  PrinterDiscoveryService._internal();

  List<Printer> _cache = const [];
  bool _hasLoaded = false;
  bool? _canList;

  /// Printers from the last [refresh]. Empty until one has run.
  List<Printer> get printers => List.unmodifiable(_cache);

  bool get hasLoaded => _hasLoaded;

  bool get isEmpty => _hasLoaded && _cache.isEmpty;

  /// Whether this platform can enumerate printers at all.
  ///
  /// True on Windows, which is the target. Checked rather than assumed so
  /// the settings screen can explain itself instead of showing an empty
  /// dropdown on a platform that simply does not support enumeration.
  Future<bool> canListPrinters() async {
    if (_canList != null) return _canList!;
    try {
      final info = await Printing.info();
      _canList = info.canListPrinters;
    } catch (_) {
      _canList = false;
    }
    return _canList!;
  }

  /// Whether printing is supported at all on this platform.
  Future<bool> canPrint() async {
    try {
      return (await Printing.info()).canPrint;
    } catch (_) {
      return false;
    }
  }

  /// Re-queries the operating system.
  ///
  /// Backs the "Refresh" button in Printer Settings, for the common case
  /// of plugging a printer in after the app was already open.
  Future<List<Printer>> refresh() async {
    try {
      if (!await canListPrinters()) {
        _cache = const [];
        _hasLoaded = true;
        return _cache;
      }

      final found = await Printing.listPrinters();
      final sorted = List<Printer>.from(found)
        ..sort((a, b) {
          if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });

      _cache = sorted;
      _hasLoaded = true;
      return _cache;
    } catch (e) {
      _hasLoaded = true;
      throw PrinterException(
        'Unable to read the list of installed printers. '
        '${Platform.isWindows ? 'Check that the Windows print spooler '
            'service is running.' : ''}'
            .trim(),
        e,
      );
    }
  }

  /// Printers already loaded, refreshing first if none have been.
  Future<List<Printer>> ensureLoaded() async {
    if (_hasLoaded) return _cache;
    return refresh();
  }

  /// Finds a printer by the name stored in settings.
  ///
  /// Falls back to a case-insensitive match so a driver that reports
  /// slightly different capitalisation after reinstall still resolves.
  Printer? findByName(String? name) {
    if (name == null || name.trim().isEmpty) return null;
    final target = name.trim();

    for (final printer in _cache) {
      if (printer.name == target) return printer;
    }
    final lower = target.toLowerCase();
    for (final printer in _cache) {
      if (printer.name.toLowerCase() == lower) return printer;
    }
    return null;
  }

  /// Resolves the printer for a job, or throws a message the UI can show.
  ///
  /// [role] appears in the error text, e.g. "QR/label" or "thermal bill".
  Future<Printer> require(String? name, String role) async {
    if (name == null || name.trim().isEmpty) {
      throw PrinterException.notSelected(role);
    }

    await ensureLoaded();
    var printer = findByName(name);

    // A printer switched on after the app started will not be in the
    // cache; re-query once before declaring it missing.
    if (printer == null) {
      await refresh();
      printer = findByName(name);
    }

    if (printer == null) {
      throw PrinterException.unavailable(name);
    }
    return printer;
  }

  /// Whether a stored printer name currently resolves. Drives the green
  /// / amber status dot next to each dropdown in Settings.
  bool isAvailable(String? name) {
    final printer = findByName(name);
    return printer != null && printer.isAvailable;
  }

  Printer? get systemDefault {
    for (final printer in _cache) {
      if (printer.isDefault) return printer;
    }
    return _cache.isEmpty ? null : _cache.first;
  }
}
