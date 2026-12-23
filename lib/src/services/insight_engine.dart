// lib/src/services/insight_engine.dart
//
// A rule-based ("if tree") insight engine — deliberately NOT a machine
// learning model. There's no training pipeline, no model runtime, and
// nothing to retrain in this app, so a real ML model would be the wrong
// tool here. This is fully offline, instant, and every insight is
// explainable: each rule is a plain Dart function you can read top to
// bottom, not a black box.
//
// Add a new insight = add one more _rule* function and register it in
// evaluate(). Nothing else needs to change.

import 'package:flutter/material.dart';
import 'package:posora/src/models/app_models.dart';

/// One insight the engine has decided is worth showing.
class Insight {
  /// Identifies which rule produced this — used to route to the right
  /// details screen and to pick an icon/color if not set explicitly.
  final String type;
  final String headline;
  final String detail;
  final IconData icon;
  final Color color;

  /// Higher = more important. The engine shows the top 3 by this score.
  final double severity;

  /// Whatever extra data the details screen for this [type] needs —
  /// e.g. the full low-stock product list, not just the count.
  final Map<String, dynamic> data;

  const Insight({
    required this.type,
    required this.headline,
    required this.detail,
    required this.icon,
    required this.color,
    required this.severity,
    this.data = const {},
  });
}

class InsightEngine {
  InsightEngine._();

  static List<Insight> evaluate({
    required double todaySales,
    required double salesChangePct,
    required double yesterdaySales,
    required List<Map<String, dynamic>>
        weeklySalesData, // {day, revenue, profit}
    required List<CustomerModel>
        kataCustomers, // customers with kataBalance > 0
    required double expenseChangePct,
    required List<ProductModel> products,
  }) {
    final insights = <Insight?>[
      _ruleSalesTrend(todaySales, yesterdaySales, salesChangePct),
      _ruleBestSalesDay(weeklySalesData),
      _ruleBiggestKataRisk(kataCustomers),
      _ruleLowStock(products),
      _ruleMarginOutlier(products),
      _ruleExpenseChange(expenseChangePct),
    ].whereType<Insight>().toList();

    insights.sort((a, b) => b.severity.compareTo(a.severity));
    return insights;
  }

  // ── Rules ──────────────────────────────────────────────────────────────

  static Insight? _ruleSalesTrend(
      double today, double yesterday, double changePct) {
    if (yesterday <= 0) {
      return const Insight(
        type: 'salesTrend',
        headline: 'Welcome back!',
        detail: 'Your store is open and ready.',
        icon: Icons.storefront_rounded,
        color: Color(0xFF4F6EF7),
        severity: 20,
      );
    }
    if (changePct > 10) {
      return Insight(
        type: 'salesTrend',
        headline: 'Sales are up',
        detail: '${changePct.toStringAsFixed(1)}% vs yesterday — great day!',
        icon: Icons.trending_up_rounded,
        color: const Color(0xFF00C896),
        severity: 60 + changePct.clamp(0, 40),
        data: {'today': today, 'yesterday': yesterday, 'changePct': changePct},
      );
    }
    if (changePct < -10) {
      return Insight(
        type: 'salesTrend',
        headline: 'Sales are down',
        detail: '${changePct.abs().toStringAsFixed(1)}% vs yesterday.',
        icon: Icons.trending_down_rounded,
        color: const Color(0xFFFF4D6A),
        severity: 65 + changePct.abs().clamp(0, 35),
        data: {'today': today, 'yesterday': yesterday, 'changePct': changePct},
      );
    }
    return Insight(
      type: 'salesTrend',
      headline: 'Steady day',
      detail: 'Sales are about the same as yesterday.',
      icon: Icons.show_chart_rounded,
      color: const Color(0xFF4F6EF7),
      severity: 15,
      data: {'today': today, 'yesterday': yesterday, 'changePct': changePct},
    );
  }

  static Insight? _ruleBestSalesDay(List<Map<String, dynamic>> week) {
    if (week.isEmpty) return null;
    final best = week.reduce(
        (a, b) => (a['revenue'] as double) >= (b['revenue'] as double) ? a : b);
    final rev = best['revenue'] as double;
    if (rev <= 0) return null;
    return Insight(
      type: 'bestDay',
      headline: '${best['day']} was your best day',
      detail: 'Rs ${_fmt(rev)} in sales this week.',
      icon: Icons.calendar_month_rounded,
      color: const Color(0xFFFFB020),
      severity: 45,
      data: {'week': week},
    );
  }

  static Insight? _ruleBiggestKataRisk(List<CustomerModel> kataCustomers) {
    if (kataCustomers.isEmpty) return null;
    final sorted = [...kataCustomers]
      ..sort((a, b) => b.kataBalance.compareTo(a.kataBalance));
    final top = sorted.first;
    if (top.kataBalance <= 0) return null;
    return Insight(
      type: 'kataRisk',
      headline: '${top.name} owes the most kata',
      detail: 'Rs ${_fmt(top.kataBalance)} outstanding.',
      icon: Icons.book_rounded,
      color: const Color(0xFFFF8C42),
      severity: (55 + (top.kataBalance / 1000)).clamp(0, 95),
      data: {'customer': top, 'allKataCustomers': sorted},
    );
  }

  static Insight? _ruleLowStock(List<ProductModel> products) {
    final outOfStock =
        products.where((p) => p.isActive && p.stock <= 0).toList();
    final lowStock = products
        .where((p) => p.isActive && p.stock > 0 && p.stock <= p.lowStockAlert)
        .toList();
    final total = outOfStock.length + lowStock.length;
    if (total == 0) return null;
    final headline = outOfStock.isNotEmpty
        ? '${outOfStock.length} product${outOfStock.length == 1 ? '' : 's'} out of stock'
        : '$total product${total == 1 ? '' : 's'} running low';
    return Insight(
      type: 'lowStock',
      headline: headline,
      detail: outOfStock.isNotEmpty
          ? 'Plus ${lowStock.length} more running low. Tap to review.'
          : 'Tap to review before you run out.',
      icon: Icons.inventory_2_rounded,
      color: const Color(0xFFFF4D6A),
      severity: outOfStock.isNotEmpty ? 80 : 60,
      data: {'outOfStock': outOfStock, 'lowStock': lowStock},
    );
  }

  static Insight? _ruleMarginOutlier(List<ProductModel> products) {
    final withMargin =
        products.where((p) => p.isActive && p.margin > 0).toList();
    if (withMargin.isEmpty) return null;
    withMargin.sort((a, b) => a.margin.compareTo(b.margin));
    final thinnest = withMargin.first;
    if (thinnest.margin >= 10) return null; // not worth flagging
    return Insight(
      type: 'marginOutlier',
      headline: '${thinnest.name} has a thin margin',
      detail: 'Only ${thinnest.margin.toStringAsFixed(1)}% — check your cost.',
      icon: Icons.percent_rounded,
      color: const Color(0xFF9B59B6),
      severity: 35,
      data: {'product': thinnest},
    );
  }

  static Insight? _ruleExpenseChange(double changePct) {
    if (changePct <= 20) return null;
    return Insight(
      type: 'expenseChange',
      headline: 'Expenses are climbing',
      detail: 'Up ${changePct.toStringAsFixed(1)}% vs last month.',
      icon: Icons.money_off_rounded,
      color: const Color(0xFFFF4D6A),
      severity: 50,
      data: {'changePct': changePct},
    );
  }

  static String _fmt(double v) {
    if (v >= 1000) {
      return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
    }
    return v.toStringAsFixed(0);
  }
}
