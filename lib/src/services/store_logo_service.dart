// lib/src/services/store_logo_service.dart
//
// The shop's logo: picked once in Settings → Business Profile, printed at the
// top of every receipt and statement.
//
// Stored in the database (table app_assets) as a small black-and-white-friendly
// PNG, so on a shop network every PC prints the same logo.

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'package:posora/db/database_helper.dart';

class StoreLogoService {
  StoreLogoService._();
  static final StoreLogoService instance = StoreLogoService._();

  static const _key = 'store_logo';
  static const int _maxWidth = 400; // plenty for an 80 mm roll
  static const int _maxPickBytes = 8 * 1024 * 1024;

  /// The logo as PNG bytes, or null when none is set. Screens listen to this.
  final Rxn<Uint8List> logo = Rxn<Uint8List>();

  bool _listening = false;

  Uint8List? get bytes => logo.value;
  bool get hasLogo => logo.value != null;

  Future<void> load() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('app_assets',
          columns: ['data'], where: 'key = ?', whereArgs: [_key], limit: 1);
      if (rows.isEmpty || rows.first['data'] == null) {
        logo.value = null;
      } else {
        logo.value = Uint8List.fromList((rows.first['data'] as List).cast<int>());
      }
    } catch (e) {
      debugPrint('[logo] load failed: $e');
    }
    // Another PC changed the logo → reload.
    if (!_listening) {
      _listening = true;
      DatabaseHelper.instance.onChange.listen((t) {
        if (t == 'app_assets') load();
      });
    }
  }

  /// Opens the file chooser. Returns null when saved, otherwise a message.
  Future<String?> pickAndSave() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (res == null || res.files.isEmpty) return 'cancelled';
      final f = res.files.first;
      final raw = f.bytes;
      if (raw == null || raw.isEmpty) return 'Could not read that file.';
      if (raw.length > _maxPickBytes) {
        return 'That picture is too big (max 8 MB). Choose a smaller one.';
      }
      final png = await _normalize(raw);
      final db = await DatabaseHelper.instance.database;
      await db.insert('app_assets', {'key': _key, 'data': png},
          conflictAlgorithm: ConflictAlgorithm.replace);
      DatabaseHelper.instance.notifyChange('app_assets');
      logo.value = png;
      return null;
    } catch (e) {
      return 'Could not use that picture: $e';
    }
  }

  Future<void> remove() async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('app_assets', where: 'key = ?', whereArgs: [_key]);
    DatabaseHelper.instance.notifyChange('app_assets');
    logo.value = null;
  }

  /// Shrinks to at most 400 px wide and flattens onto white in grey tones
  /// (transparent corners print white, colours print as clean greys).
  Future<Uint8List> _normalize(Uint8List src) async {
    // Find the real width first so small logos are never stretched.
    final probeCodec = await ui.instantiateImageCodec(src);
    final probe = (await probeCodec.getNextFrame()).image;
    final w0 = probe.width;
    probe.dispose();

    final codec = await ui.instantiateImageCodec(src,
        targetWidth: w0 > _maxWidth ? _maxWidth : null);
    final img = (await codec.getNextFrame()).image;
    final w = img.width, h = img.height;
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    if (data == null) throw StateError('unreadable picture');

    final px = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    for (var i = 0; i < px.length; i += 4) {
      final a = px[i + 3] / 255.0;
      final lum = 0.299 * px[i] + 0.587 * px[i + 1] + 0.114 * px[i + 2];
      final v = (lum * a + 255 * (1 - a)).round().clamp(0, 255);
      px[i] = v;
      px[i + 1] = v;
      px[i + 2] = v;
      px[i + 3] = 255;
    }

    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, done.complete);
    final flat = await done.future;
    final png = await flat.toByteData(format: ui.ImageByteFormat.png);
    flat.dispose();
    if (png == null) throw StateError('could not encode the picture');
    return png.buffer.asUint8List();
  }
}
