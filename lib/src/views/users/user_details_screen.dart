// lib/src/views/users/user_details_screen.dart
//
// One user's performance: how much they sold, how much they returned,
// net, profit and every sale / return they made. Super Admin only.

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/db/user_dao.dart';
import 'package:posora/src/models/user_model.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/stock/stock_ui.dart';

enum _Period { today, week, month, all }

class UserDetailsScreen extends StatefulWidget {
  final AppUser user;
  const UserDetailsScreen({super.key, required this.user});

  @override
  State<UserDetailsScreen> createState() => _UserDetailsScreenState();
}

class _UserDetailsScreenState extends State<UserDetailsScreen> {
  _Period _period = _Period.today;
  String _filter = 'all'; // all | sales | returns
  bool _loading = true;
  UserSalesStats _stats = const UserSalesStats();
  List<UserSaleRow> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  (DateTime?, DateTime?) _range() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    switch (_period) {
      case _Period.today:
        return (today, end);
      case _Period.week:
        return (today.subtract(const Duration(days: 6)), end);
      case _Period.month:
        return (DateTime(now.year, now.month, 1), end);
      case _Period.all:
        return (null, null);
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final (from, to) = _range();
    final dao = UserDao.instance;
    final stats = await dao.salesStats(widget.user.id, from: from, to: to);
    final rows = await dao.recentSales(widget.user.id, from: from, to: to);
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _rows = rows;
      _loading = false;
    });
  }

  String _periodLabel(_Period p) => switch (p) {
        _Period.today => 'Today',
        _Period.week => 'Last 7 days',
        _Period.month => 'This month',
        _Period.all => 'All time',
      };

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final shown = _rows.where((r) {
      if (_filter == 'sales') return !r.isReturn;
      if (_filter == 'returns') return r.isReturn;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: C.bg,
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // ── Header ───────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 24, 14),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: C.cardBorder))),
          child: Row(children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () => Get.back(),
              icon: Icon(Icons.arrow_back_rounded, color: C.text),
            ),
            CircleAvatar(
              radius: 22,
              backgroundColor: u.role.color.withOpacity(0.15),
              child: Text(u.initials,
                  style: TextStyle(
                      color: u.role.color, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(u.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: C.text,
                            fontSize: 19,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 10),
                  _pill(u.role.label, u.role.color),
                  if (!u.isActive) ...[
                    const SizedBox(width: 6),
                    _pill('Switched off', AppColors.red),
                  ],
                ]),
                const SizedBox(height: 2),
                Text(
                    '@${u.username} · '
                    '${u.lastLogin == null ? 'never logged in' : 'last login ${_fmtDateTime(u.lastLogin!)}'}',
                    style: TextStyle(color: C.textSub, fontSize: 12)),
              ]),
            ),
          ]),
        ),

        // ── Period chips ─────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
          child: Wrap(spacing: 8, children: [
            for (final p in _Period.values)
              sChip(_periodLabel(p), _period == p, () {
                _period = p;
                _load();
              }),
          ]),
        ),

        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.primary))
              : ListView(padding: const EdgeInsets.all(24), children: [
                  // ── Stat cards ─────────────────────────────────────────
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    _stat('Total sold', fmtMoney(_stats.sold),
                        '${_stats.saleCount} sale${_stats.saleCount == 1 ? '' : 's'}',
                        AppColors.green, Icons.trending_up_rounded),
                    _stat('Returned', fmtMoney(_stats.returned),
                        '${_stats.returnCount} return${_stats.returnCount == 1 ? '' : 's'}'
                        '${_stats.sold > 0 ? ' · ${_stats.returnRate.toStringAsFixed(1)}% of sold' : ''}',
                        AppColors.red, Icons.undo_rounded),
                    _stat('Net sales', fmtMoney(_stats.net),
                        'sold minus returned', AppColors.primary,
                        Icons.account_balance_wallet_rounded),
                    _stat('Profit', fmtMoney(_stats.profit),
                        'after returns', AppColors.purple,
                        Icons.savings_rounded),
                    _stat('Items sold', _stats.items.toStringAsFixed(0),
                        'average sale ${fmtMoney(_stats.avgSale)}',
                        AppColors.orange, Icons.shopping_bag_rounded),
                  ]),
                  const SizedBox(height: 24),

                  // ── Transactions ───────────────────────────────────────
                  Row(children: [
                    Text('Sales and returns',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                    const Spacer(),
                    sChip('All', _filter == 'all',
                        () => setState(() => _filter = 'all')),
                    const SizedBox(width: 6),
                    sChip('Sales', _filter == 'sales',
                        () => setState(() => _filter = 'sales')),
                    const SizedBox(width: 6),
                    sChip('Returns', _filter == 'returns',
                        () => setState(() => _filter = 'returns')),
                  ]),
                  const SizedBox(height: 10),
                  if (shown.isEmpty)
                    sCard(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Text(
                              'Nothing here for ${_periodLabel(_period).toLowerCase()}.',
                              style: TextStyle(color: C.textSub)),
                        ),
                      ),
                    )
                  else
                    for (final r in shown) _row(r),
                  if (_rows.length >= 300)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('Showing the latest 300. Totals above include everything.',
                          style: TextStyle(color: C.textMuted, fontSize: 11)),
                    ),
                  if (_period == _Period.all)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                          'Sales made before user accounts were added have no seller recorded, so they are not counted here.',
                          style: TextStyle(color: C.textMuted, fontSize: 11)),
                    ),
                ]),
        ),
      ]),
    );
  }

  Widget _stat(String label, String value, String sub, Color color, IconData icon) =>
      Container(
        width: 210,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, size: 15, color: color),
            ),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: C.textSub, fontSize: 12)),
          ]),
          const SizedBox(height: 10),
          Text(value,
              style: TextStyle(
                  color: C.text, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(color: C.textMuted, fontSize: 11)),
        ]),
      );

  Widget _row(UserSaleRow r) {
    final color = r.isReturn ? AppColors.red : AppColors.green;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: C.cardBorder),
      ),
      child: Row(children: [
        Icon(r.isReturn ? Icons.undo_rounded : Icons.receipt_long_rounded,
            size: 17, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.invoiceNo,
                style: TextStyle(
                    color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
                '${r.customer} · ${r.method} · ${_fmtDateTime(r.createdAt)}',
                style: TextStyle(color: C.textSub, fontSize: 11.5)),
          ]),
        ),
        Text(
            '${r.isReturn ? '− ' : ''}${fmtMoney(r.total.abs())}',
            style: TextStyle(
                color: color, fontSize: 14, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _pill(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: c.withOpacity(0.12),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: c.withOpacity(0.35))),
        child: Text(t,
            style: TextStyle(
                color: c, fontSize: 10.5, fontWeight: FontWeight.w700)),
      );

  static String _fmtDateTime(DateTime d) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]} ${d.year}, $h:$mm ${d.hour >= 12 ? 'PM' : 'AM'}';
  }
}
