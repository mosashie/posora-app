// lib/lan/lan_protocol.dart
//
// What travels between a client PC and the main PC. Every database call a
// client makes (query, insert, update, delete, execute, batch, transaction)
// becomes one small JSON "op"; the main PC runs it on the real SQLite file
// and sends the answer back. Because the client's database object has the
// same methods as sqflite's, none of the DAOs had to change.

import 'dart:convert';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

const int lanProtocolVersion = 1;

// ── JSON-safe values (blobs are wrapped as {"$b": base64}) ──────────────────

dynamic encodeVal(Object? v) {
  if (v == null || v is num || v is String) return v;
  if (v is bool) return v ? 1 : 0;
  if (v is Uint8List) return {r'$b': base64Encode(v)};
  if (v is List) return v.map(encodeVal).toList();
  if (v is Map) {
    return v.map((k, x) => MapEntry(k.toString(), encodeVal(x)));
  }
  return v.toString();
}

dynamic decodeVal(dynamic v) {
  if (v is Map) {
    if (v.length == 1 && v.containsKey(r'$b')) {
      return base64Decode(v[r'$b'] as String);
    }
    return v.map((k, x) => MapEntry(k.toString(), decodeVal(x)));
  }
  if (v is List) return v.map(decodeVal).toList();
  return v;
}

// ── Running an op (main PC side) ────────────────────────────────────────────

List<Object?>? _list(Object? v) => (v as List?)?.cast<Object?>();

Map<String, Object?> _map(Object? v) =>
    Map<String, Object?>.from(v as Map);

ConflictAlgorithm? _conflict(Map op) {
  final i = op['conflict'] as int?;
  return i == null ? null : ConflictAlgorithm.values[i];
}

/// Runs one op on a database or transaction and returns a JSON-safe result.
Future<Object?> applyOp(DatabaseExecutor ex, Map op) async {
  switch (op['op']) {
    case 'query':
      return ex.query(
        op['table'] as String,
        distinct: op['distinct'] as bool?,
        columns: (op['columns'] as List?)?.cast<String>(),
        where: op['where'] as String?,
        whereArgs: _list(op['whereArgs']),
        groupBy: op['groupBy'] as String?,
        having: op['having'] as String?,
        orderBy: op['orderBy'] as String?,
        limit: op['limit'] as int?,
        offset: op['offset'] as int?,
      );
    case 'rawQuery':
      return ex.rawQuery(op['sql'] as String, _list(op['args']));
    case 'insert':
      return ex.insert(op['table'] as String, _map(op['values']),
          nullColumnHack: op['nullColumnHack'] as String?,
          conflictAlgorithm: _conflict(op));
    case 'rawInsert':
      return ex.rawInsert(op['sql'] as String, _list(op['args']));
    case 'update':
      return ex.update(op['table'] as String, _map(op['values']),
          where: op['where'] as String?,
          whereArgs: _list(op['whereArgs']),
          conflictAlgorithm: _conflict(op));
    case 'rawUpdate':
      return ex.rawUpdate(op['sql'] as String, _list(op['args']));
    case 'delete':
      return ex.delete(op['table'] as String,
          where: op['where'] as String?, whereArgs: _list(op['whereArgs']));
    case 'rawDelete':
      return ex.rawDelete(op['sql'] as String, _list(op['args']));
    case 'execute':
      await ex.execute(op['sql'] as String, _list(op['args']));
      return null;
    case 'batch':
      final b = ex.batch();
      for (final o in (op['ops'] as List)) {
        _addToBatch(b, o as Map);
      }
      return b.commit(
        noResult: false,
        continueOnError: op['continueOnError'] == true,
      );
    default:
      throw ArgumentError('Unknown op: ${op['op']}');
  }
}

void _addToBatch(Batch b, Map op) {
  switch (op['op']) {
    case 'query':
      b.query(op['table'] as String,
          distinct: op['distinct'] as bool?,
          columns: (op['columns'] as List?)?.cast<String>(),
          where: op['where'] as String?,
          whereArgs: _list(op['whereArgs']),
          groupBy: op['groupBy'] as String?,
          having: op['having'] as String?,
          orderBy: op['orderBy'] as String?,
          limit: op['limit'] as int?,
          offset: op['offset'] as int?);
      break;
    case 'rawQuery':
      b.rawQuery(op['sql'] as String, _list(op['args']));
      break;
    case 'insert':
      b.insert(op['table'] as String, _map(op['values']),
          nullColumnHack: op['nullColumnHack'] as String?,
          conflictAlgorithm: _conflict(op));
      break;
    case 'rawInsert':
      b.rawInsert(op['sql'] as String, _list(op['args']));
      break;
    case 'update':
      b.update(op['table'] as String, _map(op['values']),
          where: op['where'] as String?,
          whereArgs: _list(op['whereArgs']),
          conflictAlgorithm: _conflict(op));
      break;
    case 'rawUpdate':
      b.rawUpdate(op['sql'] as String, _list(op['args']));
      break;
    case 'delete':
      b.delete(op['table'] as String,
          where: op['where'] as String?, whereArgs: _list(op['whereArgs']));
      break;
    case 'rawDelete':
      b.rawDelete(op['sql'] as String, _list(op['args']));
      break;
    case 'execute':
      b.execute(op['sql'] as String, _list(op['args']));
      break;
    default:
      throw ArgumentError('Unknown batch op: ${op['op']}');
  }
}

// ── Which tables did an op change? (so other PCs can refresh live) ──────────

final RegExp _writeSql = RegExp(
    r'''^\s*(?:INSERT(?:\s+OR\s+\w+)?\s+INTO|REPLACE\s+INTO|UPDATE(?:\s+OR\s+\w+)?|DELETE\s+FROM)\s+[`"\[]?(\w+)''',
    caseSensitive: false);

Set<String> tablesWritten(Map op) {
  switch (op['op']) {
    case 'insert':
    case 'update':
    case 'delete':
      return {op['table'] as String};
    case 'rawInsert':
    case 'rawUpdate':
    case 'rawDelete':
    case 'execute':
      final m = _writeSql.firstMatch(op['sql'] as String? ?? '');
      return m == null ? <String>{} : {m.group(1)!};
    case 'batch':
      final out = <String>{};
      for (final o in (op['ops'] as List)) {
        out.addAll(tablesWritten(o as Map));
      }
      return out;
    default:
      return <String>{};
  }
}
