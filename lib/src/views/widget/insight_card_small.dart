// lib/src/views/widget/insight_card_small.dart
//
// One compact insight card. Three of these sit side by side on the
// dashboard — tapping any of them opens InsightDetailScreen for that
// specific insight.

import 'package:flutter/material.dart';
import 'package:posora/src/services/insight_engine.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

import 'package:posora/src/views/insight_detail_screen.dart';

class InsightCardSmall extends StatelessWidget {
  final Insight insight;
  InsightCardSmall({required this.insight});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => InsightDetailScreen(insight: insight),
        )),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: insight.color.withOpacity(0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: insight.color.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(insight.icon, color: insight.color, size: 14),
                ),
                const Spacer(),
                Icon(Icons.chevron_right_rounded, color: C.textMuted, size: 16),
              ]),
              const SizedBox(height: 10),
              Text(insight.headline,
                  style: TextStyle(
                      color: C.text,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Text(insight.detail,
                  style: TextStyle(color: C.textSub, fontSize: 10.5),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
