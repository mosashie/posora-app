import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/dashboard_controller.dart';

import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class OutstandingKataTable extends StatelessWidget {
  OutstandingKataTable({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<DashboardController>();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Outstanding Kata (Udhaar)',
            style: TextStyle(
              color: C.text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          // Table header
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              _hCell('Customer', flex: 3),
              _hCell('Phone', flex: 2),
              _hCell('Amount', flex: 2),
              _hCell('Last Visit', flex: 2),
              _hCell('Status', flex: 2),
            ]),
          ),
          Divider(color: C.cardBorder, height: 1),
          const SizedBox(height: 4),
          // Rows — kataList is List<CustomerModel>
          Obx(() => Column(
                children:
                    ctrl.kataList.toList().map((c) => _kataRow(c)).toList(),
              )),
        ],
      ),
    );
  }

  Widget _hCell(String label, {int flex = 1}) => Expanded(
        flex: flex,
        child: Text(label,
            style: TextStyle(
                color: C.textSub,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3)),
      );

  Widget _kataRow(CustomerModel c) {
    // Determine urgency based on lastVisit
    final daysSince = c.lastVisit != null
        ? DateTime.now().difference(c.lastVisit!).inDays
        : 999;

    final Color statusColor;
    final String statusLabel;
    if (daysSince > 30) {
      statusColor = AppColors.red;
      statusLabel = 'Overdue';
    } else if (daysSince > 14) {
      statusColor = AppColors.orange;
      statusLabel = 'Pending';
    } else {
      statusColor = AppColors.green;
      statusLabel = 'Recent';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        // Name
        Expanded(
            flex: 3,
            child: Text(c.name,
                style:
                    TextStyle(color: C.text, fontSize: 13),
                overflow: TextOverflow.ellipsis)),
        // Phone
        Expanded(
            flex: 2,
            child: Text(c.phone,
                style: TextStyle(
                    color: C.textSub, fontSize: 13))),
        // Amount
        Expanded(
            flex: 2,
            child: Text('Rs ${_fmt(c.kataBalance)}',
                style: const TextStyle(
                    color: AppColors.red,
                    fontSize: 13,
                    fontWeight: FontWeight.w600))),
        // Last visit
        Expanded(
            flex: 2,
            child: Text(c.lastVisit != null ? '${daysSince}d ago' : '—',
                style: TextStyle(
                    color: C.textSub, fontSize: 12))),
        // Status badge
        Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(statusLabel,
                  style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            )),
      ]),
    );
  }

  String _fmt(double v) {
    if (v >= 1000) {
      return '${v ~/ 1000},${(v % 1000).toStringAsFixed(0).padLeft(3, '0')}';
    }
    return v.toStringAsFixed(0);
  }
}
