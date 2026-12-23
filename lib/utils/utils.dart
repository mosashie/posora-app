// lib/src/core/utils.dart
// Shared utilities — ID generation, date helpers, formatting.

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

// ─── ID generation ────────────────────────────────────────────────────────────

const _uuid = Uuid();

/// Always use this to create IDs — consistent across the whole app
String newId() => _uuid.v4();

// ─── PIN hashing ─────────────────────────────────────────────────────────────

String hashPin(String pin) {
  final bytes = utf8.encode(pin);
  return sha256.convert(bytes).toString();
}

bool verifyPin(String pin, String hash) => hashPin(pin) == hash;

// ─── Date helpers ─────────────────────────────────────────────────────────────

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime endOfDay(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59);

DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month, 1);
DateTime endOfMonth(DateTime d) => DateTime(d.year, d.month + 1, 0, 23, 59, 59);

DateTime startOfYear(DateTime d) => DateTime(d.year, 1, 1);
DateTime endOfYear(DateTime d) => DateTime(d.year, 12, 31, 23, 59, 59);

DateTime startOfWeek(DateTime d) {
  return d.subtract(Duration(days: d.weekday - 1));
}

// ─── Formatting ───────────────────────────────────────────────────────────────

String fmtAmount(double v) {
  if (v >= 1000) {
    return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
  }
  return v.toStringAsFixed(0);
}

String fmtDate(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

String fmtDateShort(DateTime d) {
  return '${d.day}/${d.month}/${d.year}';
}

String fmtDateTime(DateTime d) {
  final h = d.hour.toString().padLeft(2, '0');
  final m = d.minute.toString().padLeft(2, '0');
  return '${fmtDate(d)}  $h:$m';
}

String fmtTimestamp() {
  final n = DateTime.now();
  final p = (int v) => v.toString().padLeft(2, '0');
  return '${n.year}${p(n.month)}${p(n.day)}_${p(n.hour)}${p(n.minute)}';
}
