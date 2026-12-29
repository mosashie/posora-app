// lib/src/views/audit/audit_info_screen.dart
//
// Sidebar → Audit. A service page: the price and what the Audit service
// will give the shop. (The audit engine itself is planned, not built yet.)
// To change the price or the feature list, edit the constants below.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/theme/ai_app_theme.dart';

const String kAuditPrice = 'Rs 12,000';
const String kAuditPeriod = 'per year';
const String kAuditContact = 'Mellitron Tech  03442324952';

/// (icon, title, what the shop gets)
const List<(IconData, String, String)> kAuditFeatures = [
  (
    Icons.dashboard_rounded,
    'Audit overview & health score',
    'One score for the whole shop, with the biggest problems first.'
  ),
  (
    Icons.point_of_sale_rounded,
    'Sales audit',
    'Sales, profit, returns and discounts compared with the last period.'
  ),
  (
    Icons.payments_rounded,
    'Cash & payment checks',
    'Cash, online and Kata payments checked against the bills.'
  ),
  (
    Icons.inventory_2_rounded,
    'Stock audit',
    'Negative stock, dead stock, items sold below cost and low stock.'
  ),
  (
    Icons.receipt_long_rounded,
    'Expense audit',
    'Duplicate, unusually large or unpaid expenses and rising costs.'
  ),
  (
    Icons.badge_rounded,
    'Staff & cashier review',
    'Discounts and returns given by each user, sales after closing time.'
  ),
  (
    Icons.groups_rounded,
    'Customer & supplier checks',
    'Customers over their credit limit, overdue Kata, supplier balances.'
  ),
  (
    Icons.rule_rounded,
    'Findings with follow-up',
    'Every problem gets a number, an owner, a deadline and a full history.'
  ),
  (
    Icons.lightbulb_rounded,
    'Advice',
    'Plain-language suggestions on what to fix and why.'
  ),
  (
    Icons.picture_as_pdf_rounded,
    'Audit reports',
    'Print or save the audit as a PDF report.'
  ),
];

class AuditInfoScreen extends StatelessWidget {
  const AuditInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: C.bg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.fact_check_rounded,
                      color: AppColors.primary, size: 26),
                ),
                const SizedBox(width: 14),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Posora Audit',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w700)),
                  Text('Find leaks, mistakes and risks in your shop',
                      style: TextStyle(color: C.textSub, fontSize: 13)),
                ]),
              ]),
              const SizedBox(height: 22),
              _priceCard(context),
              const SizedBox(height: 26),
              Text('What you get',
                  style: TextStyle(
                      color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final f in kAuditFeatures) _featureCard(f),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _priceCard(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withOpacity(0.5)),
        ),
        child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 16,
            spacing: 24,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(kAuditPrice,
                          style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 38,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Text(kAuditPeriod,
                            style: TextStyle(color: C.textSub, fontSize: 15)),
                      ),
                    ]),
                const SizedBox(height: 4),
                Text('Audit service for this shop',
                    style: TextStyle(color: C.textMuted, fontSize: 12.5)),
              ]),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('To get the Audit service, contact',
                    style: TextStyle(color: C.textSub, fontSize: 12)),
                const SizedBox(height: 4),
                Text(kAuditContact,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(
                        const ClipboardData(text: '03442324952'));
                    Get.snackbar('Copied', 'Phone number copied',
                        snackPosition: SnackPosition.BOTTOM,
                        duration: const Duration(seconds: 2));
                  },
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text('Copy number'),
                ),
              ]),
            ]),
      );

  Widget _featureCard((IconData, String, String) f) => Container(
        width: 430,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.cardBorder),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(f.$1, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.$2,
                style: TextStyle(
                    color: C.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            Text(f.$3, style: TextStyle(color: C.textSub, fontSize: 12)),
          ])),
        ]),
      );
}
