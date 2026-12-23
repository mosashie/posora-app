// lib/src/core/scanner_service.dart
// Single global barcode scanner service.
// Only ONE handler registered for the entire app lifetime.
// Whoever needs scan results registers a callback — others get nothing.

import 'package:flutter/services.dart';
import 'package:get/get.dart';

class ScannerService extends GetxService {
  static ScannerService get to => Get.find();

  String _buffer = '';
  DateTime? _lastKey;
  static const _gap = Duration(milliseconds: 60);

  // Active callback — only one at a time
  void Function(String barcode)? _listener;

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

  /// Register who receives scan results
  /// Call with null to unregister.
  void setListener(void Function(String)? fn) {
    _buffer = '';
    _lastKey = null;
    _listener = fn;
  }

  bool _handle(KeyEvent event) {
    if (_listener == null) return false;
    if (event is! KeyDownEvent) return false;

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final barcode = _buffer.trim();
      _buffer = '';
      _lastKey = null;
      if (barcode.isNotEmpty) _listener!(barcode);
      return barcode.isNotEmpty;
    }

    if (key == LogicalKeyboardKey.escape) {
      _buffer = '';
      _lastKey = null;
      return false;
    }

    final char = event.character;
    if (char == null || char.isEmpty) return false;

    final now = DateTime.now();
    final gap = _lastKey != null
        ? now.difference(_lastKey!)
        : const Duration(seconds: 1);
    _lastKey = now;

    if (gap <= _gap || _buffer.isNotEmpty) {
      _buffer += char;
      return true; // consume so it doesn't type into search/other fields
    }

    // Slow keypress = normal typing, not a scan
    _buffer = '';
    return false;
  }
}
