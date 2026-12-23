import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/controllers/settings_controller.dart';

// ─── Notification model ───────────────────────────────────────────────────────

enum NotifType { lowStock, expiry, kataDue, dailySales, newSale, system }

class AppNotif {
  final String id;
  final String title;
  final String body;
  final NotifType type;
  final DateTime createdAt;
  bool isRead;

  AppNotif({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.isRead = false,
  });

  IconData get icon {
    switch (type) {
      case NotifType.lowStock:
        return Icons.inventory_2_rounded;
      case NotifType.expiry:
        return Icons.calendar_month_rounded;
      case NotifType.kataDue:
        return Icons.book_rounded;
      case NotifType.dailySales:
        return Icons.trending_up_rounded;
      case NotifType.newSale:
        return Icons.shopping_cart_rounded;
      case NotifType.system:
        return Icons.info_rounded;
    }
  }

  Color get color {
    switch (type) {
      case NotifType.lowStock:
        return const Color(0xFFFF8C42);
      case NotifType.expiry:
        return const Color(0xFFFF4D6A);
      case NotifType.kataDue:
        return const Color(0xFFFF4D6A);
      case NotifType.dailySales:
        return const Color(0xFF00C896);
      case NotifType.newSale:
        return const Color(0xFF4F6EF7);
      case NotifType.system:
        return const Color(0xFF9B59B6);
    }
  }

  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

// ─── Controller ───────────────────────────────────────────────────────────────

class NotificationController extends GetxController {
  final _db = DatabaseService.instance;

  final notifications = <AppNotif>[].obs;
  final isLoading = false.obs;

  StreamSubscription<String>? _dataSub;
  Timer? _periodicCheck;

  int get unreadCount => notifications.where((n) => !n.isRead).length;

  @override
  void onInit() {
    super.onInit();
    _runChecks();

    // Re-check after every DB change
    _dataSub = _db.onDataChange.listen((table) {
      if (['sales', 'products', 'kata_payments'].contains(table)) {
        _runChecks();
      }
    });

    // Check every 30 minutes
    _periodicCheck =
        Timer.periodic(const Duration(minutes: 30), (_) => _runChecks());
  }

  @override
  void onClose() {
    _dataSub?.cancel();
    _periodicCheck?.cancel();
    super.onClose();
  }

  // ── All checks ────────────────────────────────────────────────────────────

  Future<void> _runChecks() async {
    try {
      final settings = Get.find<SettingsController>();
      final newNotifs = <AppNotif>[];
      final products = await _db.getProducts(activeOnly: true);

      // 1. Low stock
      if (settings.notifyLowStock.value) {
        final threshold = settings.lowStockQty.value;
        for (final p in products) {
          if (p.stock == 0) {
            final id = 'outofstock_${p.id}';
            if (!_has(id)) {
              newNotifs.add(AppNotif(
                id: id,
                title: '🚫 Out of Stock: ${p.name}',
                body: 'No units remaining — restock needed',
                type: NotifType.lowStock,
                createdAt: DateTime.now(),
              ));
            }
          } else if (p.stock <= threshold) {
            final id = 'lowstock_${p.id}_${p.stock}';
            if (!_has(id)) {
              newNotifs.add(AppNotif(
                id: id,
                title: '⚠️ Low Stock: ${p.name}',
                body: 'Only ${p.stock} ${p.unit} remaining',
                type: NotifType.lowStock,
                createdAt: DateTime.now(),
              ));
            }
          }
        }
      }

      // 2. Expiry date checks (always active)
      for (final p in products) {
        if (p.expiryDate == null) continue;
        final daysLeft = p.expiryDate!.difference(DateTime.now()).inDays;

        if (daysLeft < 0) {
          // Already expired
          final id = 'expired_${p.id}';
          if (!_has(id)) {
            newNotifs.add(AppNotif(
              id: id,
              title: '❌ Expired: ${p.name}',
              body: 'Expired on ${_fmtDate(p.expiryDate!)} — remove from shelf',
              type: NotifType.expiry,
              createdAt: DateTime.now(),
            ));
          }
        } else if (daysLeft == 0) {
          final id = 'expirestoday_${p.id}';
          if (!_has(id)) {
            newNotifs.add(AppNotif(
              id: id,
              title: '🚨 Expires Today: ${p.name}',
              body: 'This product expires today!',
              type: NotifType.expiry,
              createdAt: DateTime.now(),
            ));
          }
        } else if (daysLeft <= 5) {
          final id = 'expiring_${p.id}_${daysLeft}d';
          if (!_has(id)) {
            newNotifs.add(AppNotif(
              id: id,
              title: '⏰ Expiring Soon: ${p.name}',
              body:
                  '$daysLeft day${daysLeft == 1 ? '' : 's'} left — expires ${_fmtDate(p.expiryDate!)}',
              type: NotifType.expiry,
              createdAt: DateTime.now(),
            ));
          }
        }
      }

      // 3. Kata due
      if (settings.notifyKataDue.value) {
        final customers = await _db.getCustomers(activeOnly: true);
        final dueDays = settings.kataDueDays.value;
        for (final c in customers) {
          if (c.kataBalance > 0) {
            final daysSince = c.lastVisit != null
                ? DateTime.now().difference(c.lastVisit!).inDays
                : 999;
            if (daysSince >= dueDays) {
              final id = 'kataDue_${c.id}';
              if (!_has(id)) {
                newNotifs.add(AppNotif(
                  id: id,
                  title: '📒 Kata Due: ${c.name}',
                  body:
                      'Rs ${c.kataBalance.toStringAsFixed(0)} outstanding for $daysSince days',
                  type: NotifType.kataDue,
                  createdAt: DateTime.now(),
                ));
              }
            }
          }
        }
      }

      // 4. Daily summary
      if (settings.notifyDailySales.value) {
        final today = DateTime.now();
        final id = 'daily_${today.year}${today.month}${today.day}';
        if (!_has(id)) {
          final sales = await _db.getSales(limit: 500);
          final todaySales = sales
              .where((s) =>
                  s.createdAt.year == today.year &&
                  s.createdAt.month == today.month &&
                  s.createdAt.day == today.day)
              .toList();
          if (todaySales.isNotEmpty) {
            final total = todaySales.fold(0.0, (s, x) => s + x.total);
            newNotifs.add(AppNotif(
              id: id,
              title: '📊 Daily Summary',
              body:
                  '${todaySales.length} sales today — Rs ${_fmt(total)} revenue',
              type: NotifType.dailySales,
              createdAt: DateTime.now(),
            ));
          }
        }
      }

      if (newNotifs.isNotEmpty) {
        notifications.insertAll(0, newNotifs);
        if (notifications.length > 50) {
          notifications.removeRange(50, notifications.length);
        }
      }
    } catch (_) {}
  }

  bool _has(String id) => notifications.any((n) => n.id == id);

  void markRead(String id) {
    final idx = notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      notifications[idx].isRead = true;
      notifications.refresh();
    }
  }

  void markAllRead() {
    for (final n in notifications) n.isRead = true;
    notifications.refresh();
  }

  void remove(String id) => notifications.removeWhere((n) => n.id == id);

  void clearAll() => notifications.clear();

  void addSaleNotif(String invoiceNo, double total) {
    notifications.insert(
        0,
        AppNotif(
          id: 'sale_$invoiceNo',
          title: '✅ Sale Completed',
          body: '$invoiceNo — Rs ${_fmt(total)}',
          type: NotifType.newSale,
          createdAt: DateTime.now(),
        ));
  }

  String _fmt(double v) {
    if (v >= 1000) {
      return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
    }
    return v.toStringAsFixed(0);
  }

  String _fmtDate(DateTime d) {
    const m = [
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
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}
