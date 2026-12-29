// lib/src/services/receipt_paper_service.dart
//
// Receipt paper settings (Settings → POS Settings → Receipt printer).
// Every thermal printer has a printable width that is a little smaller than
// the paper, so the receipt must keep a margin on both sides or the right
// side (amounts) is cut off. The bottom feed leaves blank paper under the last
// line so the cutter does not cut through the text.
//
// Saved on THIS computer only (each counter PC has its own printer).

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ReceiptPaperService {
  ReceiptPaperService._();
  static final ReceiptPaperService instance = ReceiptPaperService._();

  static const _kPaper = 'receipt_paper_mm';
  static const _kMargin = 'receipt_side_margin';
  static const _kFeed = 'receipt_bottom_feed';

  /// 58 or 80 (mm).
  final RxInt paperMm = 80.obs;

  /// Blank space on EACH side, in points (1 pt = 0.35 mm).
  final RxInt sideMargin = 24.obs;

  /// Blank paper after the last line, in points.
  final RxInt bottomFeed = 34.obs;

  static int defaultMargin(int mm) => mm == 58 ? 14 : 24;

  /// Page width in points: 58 mm = 164, 80 mm = 227.
  double get pageWidthPt => paperMm.value == 58 ? 164.4 : 226.8;

  /// Width left for the text.
  double get contentWidthPt => pageWidthPt - 2 * sideMargin.value;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final mm = p.getInt(_kPaper) ?? 80;
      paperMm.value = mm == 58 ? 58 : 80;
      sideMargin.value =
          (p.getInt(_kMargin) ?? defaultMargin(paperMm.value)).clamp(2, 50);
      bottomFeed.value = (p.getInt(_kFeed) ?? 34).clamp(10, 120);
    } catch (e) {
      debugPrint('[receipt paper] load failed: $e');
    }
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kPaper, paperMm.value);
      await p.setInt(_kMargin, sideMargin.value);
      await p.setInt(_kFeed, bottomFeed.value);
    } catch (e) {
      debugPrint('[receipt paper] save failed: $e');
    }
  }

  /// Changing the paper also sets that paper's normal margin.
  Future<void> setPaper(int mm) async {
    paperMm.value = mm == 58 ? 58 : 80;
    sideMargin.value = defaultMargin(paperMm.value);
    await _save();
  }

  Future<void> setMargin(int pt) async {
    sideMargin.value = pt.clamp(2, 50);
    await _save();
  }

  Future<void> setFeed(int pt) async {
    bottomFeed.value = pt.clamp(10, 120);
    await _save();
  }

  Future<void> resetAll() async {
    paperMm.value = 80;
    sideMargin.value = defaultMargin(80);
    bottomFeed.value = 34;
    await _save();
  }
}
