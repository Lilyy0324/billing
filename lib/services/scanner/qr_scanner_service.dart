import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../utils/constants.dart';
import '../../utils/id_generator.dart';

/// Receives input from a handheld QR/barcode scanner.
///
/// Almost every USB handheld scanner is an HID *keyboard wedge*: Windows
/// sees it as a second keyboard, and a scan arrives as a rapid burst of
/// keystrokes usually terminated by Enter. There is no device to open and
/// no driver to talk to — the job is to tell a scan apart from someone
/// typing, and to catch it wherever focus happens to be.
///
/// Two signals distinguish a scan from typing:
///
///  * **Speed.** A scanner emits characters a few milliseconds apart; a
///    person cannot sustain that. A gap longer than
///    [AppConstants.scannerKeyGap] ends the current buffer.
///  * **Terminator.** Most scanners send Enter at the end. On Enter the
///    buffer is dispatched immediately.
///
/// A scanner configured *without* an Enter suffix still works: the idle
/// timer flushes the buffer once the burst stops.
class QrScannerService {
  static final QrScannerService _instance = QrScannerService._internal();
  factory QrScannerService() => _instance;
  QrScannerService._internal();

  final StringBuffer _buffer = StringBuffer();
  DateTime? _lastKeyAt;
  Timer? _idleTimer;

  final StreamController<String> _scans =
      StreamController<String>.broadcast();

  /// Normalised scan payloads, e.g. `MOB-000127`.
  Stream<String> get scans => _scans.stream;

  /// Characters buffered so far — lets the UI show a live "reading…"
  /// indicator during a burst.
  String get partial => _buffer.toString();

  bool get isReading => _buffer.isNotEmpty;

  /// Feeds a raw key event in. Returns `true` when the event was
  /// consumed as part of a scan and should not reach the focused widget.
  ///
  /// Only [KeyDownEvent] is acted on; key-up and repeat events would
  /// otherwise double every character.
  bool handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;

    final now = DateTime.now();
    final gap = _lastKeyAt == null
        ? Duration.zero
        : now.difference(_lastKeyAt!);

    // A slow keystroke means a human started typing; abandon whatever
    // partial burst was in flight rather than splicing the two together.
    if (_buffer.isNotEmpty && gap > AppConstants.scannerKeyGap) {
      _reset();
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final captured = _buffer.toString();
      _reset();
      if (_isPlausibleScan(captured)) {
        _dispatch(captured);
        return true;
      }
      return false;
    }

    if (key == LogicalKeyboardKey.tab) {
      // Some scanners are configured with a Tab suffix instead of Enter.
      final captured = _buffer.toString();
      if (_isPlausibleScan(captured)) {
        _reset();
        _dispatch(captured);
        return true;
      }
      return false;
    }

    final character = event.character;
    if (character == null || character.isEmpty) return false;
    // Ignore control characters; only printable payload data matters.
    if (character.codeUnitAt(0) < 0x20) return false;

    _buffer.write(character);
    _lastKeyAt = now;
    _restartIdleTimer();
    return false;
  }

  /// Flushes the buffer after the burst stops, for scanners with no
  /// Enter suffix.
  void _restartIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(AppConstants.scannerKeyGap * 2, () {
      final captured = _buffer.toString();
      _reset();
      // Without a terminator there is no way to be sure a short string
      // was a scan rather than typing, so only clearly scanner-shaped
      // payloads are dispatched.
      if (_looksLikeIdentifier(captured)) {
        _dispatch(captured);
      }
    });
  }

  void _dispatch(String raw) {
    final value = IdGenerator.normaliseScan(raw);
    if (value.isEmpty) return;
    if (!_scans.isClosed) _scans.add(value);
  }

  bool _isPlausibleScan(String value) =>
      IdGenerator.normaliseScan(value).length >=
      AppConstants.scannerMinLength;

  /// Recognises the two payloads the shop's stickers actually carry: an
  /// internal ID, or a bare IMEI.
  bool _looksLikeIdentifier(String value) {
    final normalised = IdGenerator.normaliseScan(value);
    if (IdGenerator.isMobileId(normalised)) return true;
    return normalised.length >= 15 &&
        RegExp(r'^\d+$').hasMatch(normalised);
  }

  void _reset() {
    _buffer.clear();
    _lastKeyAt = null;
    _idleTimer?.cancel();
    _idleTimer = null;
  }

  /// Clears any partial burst. Called when a screen that was listening
  /// goes away.
  void cancel() => _reset();

  /// Injects a value as if it had been scanned.
  ///
  /// Used by the manual-entry box on the billing screen, so typed and
  /// scanned input follow exactly the same lookup path.
  void submitManual(String value) {
    if (_isPlausibleScan(value)) _dispatch(value);
  }

  void dispose() {
    _reset();
    _scans.close();
  }
}

/// Wraps a subtree so hardware scans reach [onScan] regardless of which
/// widget currently has focus.
///
/// Put this above the billing screen (or anywhere a scan should work) and
/// staff can scan without first clicking into a text box — which is the
/// behaviour a counter actually needs.
///
/// While a text field is focused the wrapper stays out of the way unless
/// the keystrokes arrive at scanner speed, so typing a customer's name
/// never gets swallowed.
class ScannerListener extends StatefulWidget {
  final Widget child;
  final void Function(String code) onScan;

  /// Set false to suspend capture, e.g. while a modal dialog is open.
  final bool enabled;

  const ScannerListener({
    super.key,
    required this.child,
    required this.onScan,
    this.enabled = true,
  });

  @override
  State<ScannerListener> createState() => _ScannerListenerState();
}

class _ScannerListenerState extends State<ScannerListener> {
  final QrScannerService _scanner = QrScannerService();
  late final StreamSubscription<String> _subscription;
  final FocusNode _focusNode = FocusNode(
    debugLabel: 'ScannerListener',
    skipTraversal: true,
    canRequestFocus: true,
  );

  @override
  void initState() {
    super.initState();
    _subscription = _scanner.scans.listen((code) {
      if (widget.enabled && mounted) widget.onScan(code);
    });
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _subscription.cancel();
    _focusNode.dispose();
    _scanner.cancel();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (!widget.enabled || !mounted) return false;
    // Never returns true for ordinary typing, so focused text fields keep
    // receiving their keystrokes; only a completed scan is consumed.
    return _scanner.handleKeyEvent(event);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
