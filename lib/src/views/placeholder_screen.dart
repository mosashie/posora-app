import 'package:flutter/material.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class PlaceholderScreen extends StatelessWidget {
  final String title;
  final String emoji;

  PlaceholderScreen({
    super.key,
    required this.title,
    required this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 56)),
          const SizedBox(height: 16),
          Text(title,
              style: TextStyle(
                  color: C.text,
                  fontSize: 22,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('Coming soon.',
              style: TextStyle(color: C.textSub, fontSize: 14)),
        ],
      ),
    );
  }
}
