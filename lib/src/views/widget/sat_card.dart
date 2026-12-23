import 'package:flutter/material.dart';
import '../../theme/ai_app_theme.dart';

class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String changeText;
  final Color? valueColor;
  final bool isWarning;
  final bool? obscure;

  StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.changeText,
    this.valueColor,
    this.isWarning = false,
    this.obscure,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.cardBorder, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  color: C.textSub,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: TextStyle(
                  color: valueColor,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    isWarning
                        ? Icons.warning_amber_rounded
                        : Icons.arrow_upward_rounded,
                    size: 12,
                    color: isWarning ? AppColors.orange : AppColors.green,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    changeText,
                    style: TextStyle(
                      color: isWarning ? AppColors.orange : AppColors.green,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Container(
            child: const Icon(Icons.remove_red_eye_sharp),
          ),
        ],
      ),
    );
  }
}
