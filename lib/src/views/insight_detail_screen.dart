// lib/src/views/insight/insight_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/services/insight_engine.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class InsightDetailScreen extends StatelessWidget {
  final Insight insight;
  InsightDetailScreen({required this.insight});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        iconTheme: IconThemeData(color: C.text),
        title: Text('Insight', style: TextStyle(color: C.text, fontSize: 16)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Header — same for every insight type
          Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: insight.color.withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(insight.icon, color: insight.color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(insight.headline,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 17,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(insight.detail,
                      style: TextStyle(color: C.textSub, fontSize: 13)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 24),
          Divider(color: C.cardBorder, height: 1),
          const SizedBox(height: 20),

          // Type-specific extra content
          ..._extraContent(),
        ]),
      ),
    );
  }

  List<Widget> _extraContent() {
    switch (insight.type) {
      case 'kataRisk':
        return _kataRiskContent();
      case 'lowStock':
        return _lowStockContent();
      case 'marginOutlier':
        return _marginOutlierContent();
      case 'bestDay':
        return _bestDayContent();
      case 'salesTrend':
        return _salesTrendContent();
      default:
        return const [];
    }
  }

  List<Widget> _kataRiskContent() {
    final all =
        (insight.data['allKataCustomers'] as List?)?.cast<CustomerModel>() ??
            const <CustomerModel>[];
    if (all.isEmpty) return const [];
    return [
      Text('All customers with outstanding kata',
          style: TextStyle(
              color: C.textSub, fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      ...all.map((c) => _row(c.name, 'Rs ${c.kataBalance.toStringAsFixed(0)}')),
    ];
  }

  List<Widget> _lowStockContent() {
    final outOfStock =
        (insight.data['outOfStock'] as List?)?.cast<ProductModel>() ??
            const <ProductModel>[];
    final lowStock =
        (insight.data['lowStock'] as List?)?.cast<ProductModel>() ??
            const <ProductModel>[];
    return [
      if (outOfStock.isNotEmpty) ...[
        Text('Out of stock',
            style: TextStyle(
                color: AppColors.red,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        ...outOfStock.map((p) => _row(p.name, '0 ${p.unit}')),
        const SizedBox(height: 16),
      ],
      if (lowStock.isNotEmpty) ...[
        Text('Running low',
            style: TextStyle(
                color: AppColors.orange,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        ...lowStock.map((p) => _row(p.name, '${p.stock} ${p.unit}')),
      ],
    ];
  }

  List<Widget> _marginOutlierContent() {
    final p = insight.data['product'] as ProductModel?;
    if (p == null) return const [];
    return [
      _row('Sell price', 'Rs ${p.price.toStringAsFixed(0)}'),
      _row('Cost price', 'Rs ${p.costPrice.toStringAsFixed(0)}'),
      _row('Margin', '${p.margin.toStringAsFixed(1)}%'),
    ];
  }

  List<Widget> _bestDayContent() {
    final week =
        (insight.data['week'] as List?)?.cast<Map<String, dynamic>>() ??
            const <Map<String, dynamic>>[];
    if (week.isEmpty) return const [];
    return [
      Text('This week',
          style: TextStyle(
              color: C.textSub, fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      ...week.map((d) => _row(d['day'] as String,
          'Rs ${(d['revenue'] as double).toStringAsFixed(0)}')),
    ];
  }

  List<Widget> _salesTrendContent() {
    final today = insight.data['today'] as double?;
    final yesterday = insight.data['yesterday'] as double?;
    if (today == null || yesterday == null) return const [];
    return [
      _row('Today', 'Rs ${today.toStringAsFixed(0)}'),
      _row('Yesterday', 'Rs ${yesterday.toStringAsFixed(0)}'),
    ];
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: C.textSub, fontSize: 13)),
            Text(value,
                style: TextStyle(
                    color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
