// lib/src/utils/scanner_services.dart
//
// Single global barcode scanner service.
// A scanner types the barcode very fast and ends with Enter. This service
// recognises that and hands the barcode to whoever registered a listener.
//
// Rules that keep NORMAL typing safe:
//  * A pause of more than ~120 ms ends whatever was being collected, so the
//    keyboard can never get "stuck" swallowing keys.
//  * Enter only counts as "end of scan" when at least 3 fast characters were
//    collected; otherwise Enter goes through (next field / submit).
//  * On the POS screen, typing in any text field other than the product
//    search box is never touched (customer name, phone, discount ...).
//  * Closing a dialog goes back to the screen's own scanner (restoreDefault),
//    never to the POS scanner on a screen that is not POS.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class ScannerService extends GetxService {
  static ScannerService get to => Get.find();

  String _buffer = '';
  // The key that may turn out to be the FIRST character of a scan: it is
  // typed normally (it looks like a slow key), and joins the scan when the
  // next key follows within the scanner gap.
  String _first = '';
  DateTime? _lastKey;

  /// Gap between two keys that is fast enough to be a scanner.
  static const _gap = Duration(milliseconds: 50);

  /// A longer pause ends the scan being collected.
  static const _maxGap = Duration(milliseconds: 120);

  /// Shortest barcode accepted.
  static const _minLength = 3;

  // Active listener
  void Function(String barcode)? _listener;
  bool _passThroughTextFields = false;
  FocusNode? _scanField;

  // The screen's own listener (set by the POS screen while it is visible)
  void Function(String barcode)? _defaultListener;
  bool _defaultPassThrough = false;
  FocusNode? _defaultScanField;

  @override
  void onInit() {
    super.onInit();
    ServicesBinding.instance.keyboard.addHandler(_handle);
  }

  @override
  void onClose() {
    ServicesBinding.instance.keyboard.removeHandler(_handle);
    super.onClose();
  }

  /// Register who receives scan results right now (null = nobody).
  ///
  /// With [passThroughTextFields] the scanner ignores keys typed while a text
  /// field has focus, except [scanField] (the product search box).
  void setListener(void Function(String)? fn,
      {bool passThroughTextFields = false, FocusNode? scanField}) {
    _buffer = '';
    _first = '';
    _lastKey = null;
    _listener = fn;
    _passThroughTextFields = passThroughTextFields;
    _scanField = scanField;
  }

  Object? _defaultOwner;

  /// The screen that owns scanning (POS, Products) registers itself here
  /// while visible. Pass [owner] (the State) so that the screen being
  /// replaced cannot clear the registration of the screen that replaced it
  /// (Flutter builds the new screen BEFORE it disposes the old one).
  void setDefault(void Function(String)? fn,
      {bool passThroughTextFields = false,
      FocusNode? scanField,
      Object? owner}) {
    _defaultListener = fn;
    _defaultPassThrough = passThroughTextFields;
    _defaultScanField = scanField;
    _defaultOwner = owner;
    restoreDefault();
  }

  /// The screen is gone: nobody scans any more (unless another screen has
  /// registered since — then [owner] no longer matches and nothing happens).
  void clearDefault({Object? owner}) {
    if (owner != null && _defaultOwner != owner) return;
    _defaultListener = null;
    _defaultPassThrough = false;
    _defaultScanField = null;
    _defaultOwner = null;
    setListener(null);
  }

  /// A dialog / form that borrowed the scanner is closed → give it back to
  /// the visible screen (or nobody, when the POS is not on screen).
  void restoreDefault() => setListener(_defaultListener,
      passThroughTextFields: _defaultPassThrough, scanField: _defaultScanField);

  // Text boxes where a scan must still work (the price box in the POS cart:
  // the cashier scans the next shoe while the price of the last one is open).
  final Set<FocusNode> _scanOk = {};
  void allowScanIn(FocusNode n) => _scanOk.add(n);
  void disallowScanIn(FocusNode n) => _scanOk.remove(n);

  bool _typingInOtherField() {
    final f = FocusManager.instance.primaryFocus;
    if (f == null || f == _scanField || _scanOk.contains(f)) return false;
    final ctx = f.context;
    if (ctx == null) return false;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _handle(KeyEvent event) {
    final fn = _listener;
    if (fn == null) return false;
    if (event is! KeyDownEvent) return false;

    if (_passThroughTextFields && _typingInOtherField()) {
      _buffer = '';
      _first = '';
      _lastKey = null;
      return false;
    }

    final now = DateTime.now();
    final gap = _lastKey == null
        ? const Duration(seconds: 1)
        : now.difference(_lastKey!);
    // a pause ends whatever was being collected
    if (_buffer.isNotEmpty && gap > _maxGap) _buffer = '';

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final code = _buffer.trim();
      _buffer = '';
      _first = '';
      _lastKey = null;
      if (code.length >= _minLength) {
        fn(code);
        return true; // it was a scan: do not also press Enter in the UI
      }
      return false; // normal Enter
    }

    if (key == LogicalKeyboardKey.escape) {
      _buffer = '';
      _first = '';
      _lastKey = null;
      return false;
    }

    final char = event.character;
    if (char == null || char.isEmpty) return false;
    _lastKey = now;

    if (gap <= _gap || (_buffer.isNotEmpty && gap <= _maxGap)) {
      if (_buffer.isEmpty && _first.isNotEmpty) _buffer = _first;
      _first = '';
      _buffer += char;
      return true; // consume so it doesn't type into search/other fields
    }

    // Slow keypress = normal typing, not a scan. Remember it: a scan starts
    // with it when the next key follows at once.
    _buffer = '';
    _first = char;
    return false;
  }
}
