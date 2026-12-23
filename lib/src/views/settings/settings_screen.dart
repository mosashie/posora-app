import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

// ═══════════════════════════════════════════════════════════════════════════════
//  SettingsScreen
// ═══════════════════════════════════════════════════════════════════════════════

class SettingsScreen extends StatelessWidget {
  SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Get.find<SettingsController>();
    return Container(
      color: C.bg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Two-column on wide, single column on narrow
          final isWide = constraints.maxWidth >= 960;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Left nav rail ────────────────────────────────────────────
              _SettingsNav(),

              // ── Content ──────────────────────────────────────────────────
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _BusinessProfileSection(),
                      _Divider(),
                      _AppearanceSection(),
                      _Divider(),
                      _PosSection(),
                      _Divider(),
                      _NotificationsSection(),
                      _Divider(),
                      _DataBackupSection(),
                      _Divider(),
                      _SecuritySection(),
                      _Divider(),
                      _AboutSection(),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─── Left navigation rail ─────────────────────────────────────────────────────

class _SettingsNav extends StatelessWidget {
  _SettingsNav();

  static const _items = [
    (icon: Icons.store_rounded, label: 'Business Profile'),
    (icon: Icons.palette_rounded, label: 'Appearance'),
    (icon: Icons.point_of_sale_rounded, label: 'POS Settings'),
    (icon: Icons.notifications_rounded, label: 'Notifications'),
    (icon: Icons.backup_rounded, label: 'Data & Backup'),
    (icon: Icons.lock_rounded, label: 'Security'),
    (icon: Icons.info_rounded, label: 'About'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      decoration: BoxDecoration(
        color: C.sidebar, // C.sidebar,
        border: Border(right: BorderSide(color: C.cardBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(18, 20, 18, 14),
            child: Text('Settings',
                style: TextStyle(
                    color: C.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2)),
          ),
          ..._items.map((item) => _NavItem(icon: item.icon, label: item.label)),
          // Version pinned at bottom via flexible spacer
          Expanded(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(Get.find<SettingsController>().appVersion,
                    style: TextStyle(color: C.textMuted, fontSize: 10)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  _NavItem({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Scroll to section — in production use ScrollController + GlobalKey
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          Icon(icon, size: 15, color: C.textSub),
          const SizedBox(width: 9),
          Text(label,
              style: TextStyle(
                  color: C.textSub, fontSize: 12, fontWeight: FontWeight.w400)),
        ]),
      ),
    );
  }
}

// ─── Section divider ──────────────────────────────────────────────────────────

class _Divider extends StatelessWidget {
  _Divider();

  @override
  Widget build(BuildContext context) =>
      Divider(color: C.cardBorder, height: 40);
}

// ─── Section header ───────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
          Text(subtitle, style: TextStyle(color: C.textSub, fontSize: 11)),
        ]),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  1. Business Profile
// ═══════════════════════════════════════════════════════════════════════════════

class _BusinessProfileSection extends StatelessWidget {
  _BusinessProfileSection();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SettingsController>();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(
        title: 'Business Profile',
        subtitle: 'Your store details shown on receipts',
        icon: Icons.store_rounded,
        color: AppColors.primary,
      ),

      // Avatar + name banner
      Obx(() => Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withOpacity(0.2)),
            ),
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                    color: AppColors.primary, shape: BoxShape.circle),
                child: Center(
                  child: Text(
                    ctrl.businessName.value.isNotEmpty
                        ? ctrl.businessName.value[0].toUpperCase()
                        : 'D',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(ctrl.businessName.value,
                        style: TextStyle(
                            color: C.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                    Text(ctrl.businessAddress.value,
                        style: TextStyle(color: C.textSub, fontSize: 12)),
                    Text(ctrl.businessPhone.value,
                        style: TextStyle(color: C.textMuted, fontSize: 11)),
                  ])),
            ]),
          )),
      const SizedBox(height: 16),

      // Form grid
      Row(children: [
        Expanded(
            child: _field('Business Name', ctrl.businessNameCtrl,
                hint: 'e.g. Ahmed Store')),
        const SizedBox(width: 14),
        Expanded(
            child:
                _field('Owner Name', ctrl.ownerNameCtrl, hint: 'e.g. Ahmed')),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
            child: _field('Phone', ctrl.phoneCtrl,
                hint: '03XX-XXXXXXX', type: TextInputType.phone)),
        const SizedBox(width: 14),
        Expanded(
            child: _field('Email', ctrl.emailCtrl,
                hint: 'business@email.com', type: TextInputType.emailAddress)),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
            child: _field('Address', ctrl.addressCtrl,
                hint: 'Street, City', maxLines: 2)),
        const SizedBox(width: 14),
        Expanded(
            child: _field('NTN / Tax Number', ctrl.taxNumberCtrl,
                hint: 'NTN-XXXXXXX')),
      ]),
      const SizedBox(height: 16),
      _saveBtn('Save Profile', ctrl.saveProfile),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  2. Appearance
// ═══════════════════════════════════════════════════════════════════════════════

class _AppearanceSection extends StatelessWidget {
  _AppearanceSection();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SettingsController>();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(
        title: 'Appearance',
        subtitle: 'Theme, display and layout options',
        icon: Icons.palette_rounded,
        color: Color(0xFF9B59B6),
      ),

      // Theme selector
      _label('App Theme'),
      const SizedBox(height: 10),
      Obx(() => Row(children: [
            _themeCard(
              ctrl,
              AppThemeMode.dark,
              icon: Icons.dark_mode_rounded,
              label: 'Dark Mode',
              sub: 'Easy on the eyes',
              bg: const Color(0xFF0F1117),
              accent: AppColors.primary,
            ),
            const SizedBox(width: 12),
            _themeCard(
              ctrl,
              AppThemeMode.light,
              icon: Icons.light_mode_rounded,
              label: 'Light Mode',
              sub: 'Clean & bright',
              bg: const Color(0xFFF5F7FA),
              accent: AppColors.primary,
            ),
          ])),
      const SizedBox(height: 20),

      // Currency
      _label('Currency'),
      const SizedBox(height: 8),
      Obx(() => Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: C.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: C.cardBorder),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: ctrl.selectedCurrency.value,
                isExpanded: true,
                dropdownColor: C.card,
                style: TextStyle(color: C.text, fontSize: 13),
                items: ctrl.currencies
                    .map((c) => DropdownMenuItem(
                          value: c.code,
                          child: Text('${c.symbol}  ${c.code} — ${c.name}'),
                        ))
                    .toList(),
                onChanged: (v) => ctrl.selectedCurrency.value = v!,
              ),
            ),
          )),
      const SizedBox(height: 20),

      // Display options
      _label('Display Options'),
      const SizedBox(height: 8),
      Obx(() => Column(children: [
            _toggleRow(
              'Compact Mode',
              'Smaller rows and cards to fit more on screen',
              Icons.view_compact_rounded,
              ctrl.compactMode.value,
              (v) => ctrl.compactMode.value = v,
            ),
            _toggleRow(
              'Show Product Images',
              'Display emoji icons on product cards',
              Icons.image_rounded,
              ctrl.showProductImages.value,
              (v) => ctrl.showProductImages.value = v,
            ),
          ])),
    ]);
  }

  Widget _themeCard(
    SettingsController ctrl,
    AppThemeMode mode, {
    required IconData icon,
    required String label,
    required String sub,
    required Color bg,
    required Color accent,
  }) {
    final isActive = ctrl.themeMode.value == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => ctrl.setTheme(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isActive ? accent.withOpacity(0.1) : C.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive ? accent : C.cardBorder,
              width: isActive ? 2 : 1,
            ),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: C.cardBorder),
                ),
                child:
                    Icon(icon, color: isActive ? accent : C.textSub, size: 20),
              ),
              const Spacer(),
              if (isActive)
                Container(
                  width: 20,
                  height: 20,
                  decoration:
                      BoxDecoration(color: accent, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded,
                      color: Colors.white, size: 12),
                ),
            ]),
            const SizedBox(height: 10),
            Text(label,
                style: TextStyle(
                    color: isActive ? C.text : C.textSub,
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500)),
            Text(sub, style: TextStyle(color: C.textMuted, fontSize: 11)),
          ]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  3. POS Settings
// ═══════════════════════════════════════════════════════════════════════════════

class _PosSection extends StatelessWidget {
  _PosSection();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SettingsController>();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(
        title: 'POS Settings',
        subtitle: 'Tax, receipts, stock and sale behaviour',
        icon: Icons.point_of_sale_rounded,
        color: AppColors.green,
      ),
      Obx(() => Column(children: [
            // Tax
            _toggleRow(
              'Enable GST / Tax',
              'Add tax to all sales automatically',
              Icons.receipt_long_rounded,
              ctrl.taxEnabled.value,
              (v) => ctrl.taxEnabled.value = v,
            ),
            if (ctrl.taxEnabled.value) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
                child: Row(children: [
                  Text('Tax Rate (%)',
                      style: TextStyle(color: C.textSub, fontSize: 12)),
                  const Spacer(),
                  _numStepper(
                    value: ctrl.taxRate.value.toInt(),
                    onDec: () {
                      if (ctrl.taxRate.value > 0) ctrl.taxRate.value -= 1;
                    },
                    onInc: () {
                      if (ctrl.taxRate.value < 50) ctrl.taxRate.value += 1;
                    },
                    suffix: '%',
                  ),
                ]),
              ),
            ],
            _toggleRow(
              'Enable Kata (Credit Sales)',
              'Allow customers to buy on credit',
              Icons.book_rounded,
              ctrl.kataEnabled.value,
              (v) => ctrl.kataEnabled.value = v,
            ),
            _toggleRow(
              'Print Receipt on Sale',
              'Automatically show receipt after checkout',
              Icons.print_rounded,
              ctrl.receiptEnabled.value,
              (v) => ctrl.receiptEnabled.value = v,
            ),
            _toggleRow(
              'Auto-Hold Cart on Switch',
              'Save cart when switching screens',
              Icons.pause_rounded,
              ctrl.autoHoldOnSwitch.value,
              (v) => ctrl.autoHoldOnSwitch.value = v,
            ),
            _toggleRow(
              'Low Stock Alerts',
              'Warn when product stock falls below threshold',
              Icons.warning_amber_rounded,
              ctrl.lowStockAlert.value,
              (v) => ctrl.lowStockAlert.value = v,
            ),
            if (ctrl.lowStockAlert.value) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
                child: Row(children: [
                  Text('Alert when stock below',
                      style: TextStyle(color: C.textSub, fontSize: 12)),
                  const Spacer(),
                  _numStepper(
                    value: ctrl.lowStockQty.value,
                    onDec: () {
                      if (ctrl.lowStockQty.value > 1) ctrl.lowStockQty.value--;
                    },
                    onInc: () => ctrl.lowStockQty.value++,
                    suffix: ' units',
                  ),
                ]),
              ),
            ],
          ])),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  4. Notifications
// ═══════════════════════════════════════════════════════════════════════════════

class _NotificationsSection extends StatelessWidget {
  _NotificationsSection();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SettingsController>();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(
        title: 'Notifications',
        subtitle: 'Alerts and reminders',
        icon: Icons.notifications_rounded,
        color: AppColors.orange,
      ),
      Obx(() => Column(children: [
            _toggleRow(
              'Low Stock Notification',
              'Alert when products run low',
              Icons.inventory_rounded,
              ctrl.notifyLowStock.value,
              (v) => ctrl.notifyLowStock.value = v,
            ),
            _toggleRow(
              'Kata Due Reminder',
              'Remind when customers have overdue credit',
              Icons.book_rounded,
              ctrl.notifyKataDue.value,
              (v) => ctrl.notifyKataDue.value = v,
            ),
            if (ctrl.notifyKataDue.value) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
                child: Row(children: [
                  Text('Alert after days overdue',
                      style: TextStyle(color: C.textSub, fontSize: 12)),
                  const Spacer(),
                  _numStepper(
                    value: ctrl.kataDueDays.value,
                    onDec: () {
                      if (ctrl.kataDueDays.value > 7)
                        ctrl.kataDueDays.value -= 7;
                    },
                    onInc: () => ctrl.kataDueDays.value += 7,
                    suffix: ' days',
                  ),
                ]),
              ),
            ],
            _toggleRow(
              'Daily Sales Summary',
              'End-of-day summary notification',
              Icons.bar_chart_rounded,
              ctrl.notifyDailySales.value,
              (v) => ctrl.notifyDailySales.value = v,
            ),
          ])),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  5. Data & Backup
// ═══════════════════════════════════════════════════════════════════════════════

class _DataBackupSection extends StatelessWidget {
  _DataBackupSection();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SettingsController>();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(
        title: 'Data & Backup',
        subtitle: 'Export, import and manage your database',
        icon: Icons.backup_rounded,
        color: AppColors.primary,
      ),

      // Last backup info
      Obx(() => Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: C.cardBorder),
            ),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.green.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.cloud_done_rounded,
                    color: AppColors.green, size: 18),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Last Backup',
                    style: TextStyle(
                        color: C.textSub,
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
                Text(ctrl.lastBackupStr,
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ]),
              const Spacer(),
              if (ctrl.backupMessage.value.isNotEmpty)
                Flexible(
                  child: Text(ctrl.backupMessage.value,
                      style: TextStyle(color: C.textMuted, fontSize: 11),
                      overflow: TextOverflow.ellipsis),
                ),
            ]),
          )),
      const SizedBox(height: 16),

      // Action cards
      Row(children: [
        Expanded(
          child: _actionCard(
            icon: Icons.download_rounded,
            emoji: '💾',
            title: 'Export Database',
            sub: 'Download full backup as JSON\nIncludes all data & settings',
            color: AppColors.primary,
            loading: Get.find<SettingsController>().isExporting,
            onTap: ctrl.exportDatabase,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _actionCard(
            icon: Icons.upload_rounded,
            emoji: '📂',
            title: 'Import / Restore',
            sub: 'Restore from a backup JSON\nWill overwrite current data',
            color: AppColors.orange,
            loading: Get.find<SettingsController>().isImporting,
            onTap: ctrl.importDatabase,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _actionCard(
            icon: Icons.table_chart_rounded,
            emoji: '📊',
            title: 'Export CSV',
            sub: 'Export sales data as CSV\nOpen in Excel or Sheets',
            color: AppColors.green,
            loading: Get.find<SettingsController>().isExporting,
            onTap: ctrl.exportCSV,
          ),
        ),
      ]),
      const SizedBox(height: 12),

      // What's included
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.05),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.primary.withOpacity(0.2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Backup includes:',
              style: TextStyle(
                  color: C.text, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                '👥 Customers',
                '📦 Products',
                '🗂 Categories',
                '📒 Kata Records',
                '🧾 Expenses',
                '💰 Transactions',
                '⚙️ Settings',
              ]
                  .map((label) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: C.card,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: C.cardBorder),
                        ),
                        child: Text(label,
                            style: TextStyle(color: C.textSub, fontSize: 11)),
                      ))
                  .toList()),
        ]),
      ),
      const SizedBox(height: 16),

      // Danger zone
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.red.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.red.withOpacity(0.25)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.warning_rounded, color: AppColors.red, size: 16),
            const SizedBox(width: 7),
            const Text('Danger Zone',
                style: TextStyle(
                    color: AppColors.red,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          Text(
            'Permanently delete all data. This cannot be undone. '
            'Please export a backup before proceeding.',
            style: TextStyle(color: C.textSub, fontSize: 12),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => _confirmClearData(context, ctrl),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.red.withOpacity(0.4)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.delete_forever_rounded,
                    color: AppColors.red, size: 15),
                const SizedBox(width: 7),
                const Text('Clear All Data',
                    style: TextStyle(
                        color: AppColors.red,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _actionCard({
    required IconData icon,
    required String emoji,
    required String title,
    required String sub,
    required Color color,
    required RxBool loading,
    required Future<void> Function() onTap,
  }) =>
      GestureDetector(
        onTap: () => onTap(),
        child: Obx(() => AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: loading.value ? color.withOpacity(0.12) : C.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: loading.value ? color.withOpacity(0.4) : C.cardBorder,
                  width: loading.value ? 1.5 : 1,
                ),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 26)),
                    const SizedBox(height: 10),
                    if (loading.value)
                      SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: color))
                    else
                      Icon(icon, color: color, size: 20),
                    const SizedBox(height: 8),
                    Text(title,
                        style: TextStyle(
                            color: loading.value ? color : C.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(sub,
                        style: TextStyle(color: C.textMuted, fontSize: 11),
                        maxLines: 2),
                  ]),
            )),
      );

  void _confirmClearData(BuildContext ctx, SettingsController ctrl) {
    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(children: [
          Icon(Icons.warning_rounded, color: AppColors.red, size: 20),
          const SizedBox(width: 8),
          Text('Clear All Data?',
              style: TextStyle(color: C.text, fontWeight: FontWeight.w700)),
        ]),
        content: Text(
          'This will permanently delete all customers, products, '
          'transactions and settings. This action cannot be undone.',
          style: TextStyle(color: C.textSub, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('Cancel', style: TextStyle(color: C.textSub)),
          ),
          GestureDetector(
            onTap: () {
              ctrl.clearAllData();
              Get.back();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.red,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('Yes, Delete Everything',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  6. Security
// ═══════════════════════════════════════════════════════════════════════════════

class _SecuritySection extends StatelessWidget {
  _SecuritySection();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SettingsController>();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(
        title: 'Security',
        subtitle: 'PIN lock and access control',
        icon: Icons.lock_rounded,
        color: Color(0xFF9B59B6),
      ),
      Obx(() => Column(children: [
            _toggleRow(
              'App PIN Lock',
              'Require PIN to open the app',
              Icons.pin_rounded,
              ctrl.pinEnabled.value,
              (v) {
                if (v) {
                  _showPinSetup(context, ctrl);
                } else {
                  ctrl.disablePin();
                }
              },
            ),
            if (ctrl.pinEnabled.value) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: const Color(0xFF9B59B6).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: const Color(0xFF9B59B6).withOpacity(0.25)),
                ),
                child: Row(children: [
                  const Icon(Icons.lock_rounded,
                      color: Color(0xFF9B59B6), size: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('PIN is set and active',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w500)),
                  ),
                  GestureDetector(
                    onTap: () => _showPinSetup(context, ctrl),
                    child: const Text('Change PIN',
                        style: TextStyle(
                            color: Color(0xFF9B59B6),
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            ],
          ])),
    ]);
  }

  void _showPinSetup(BuildContext ctx, SettingsController ctrl) {
    final pin1 = TextEditingController();
    final pin2 = TextEditingController();

    showDialog(
      context: ctx,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 340,
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.cardBorder),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: C.cardBorder))),
              child: Row(children: [
                const Icon(Icons.pin_rounded,
                    color: Color(0xFF9B59B6), size: 18),
                const SizedBox(width: 8),
                Text('Set App PIN',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
                const Spacer(),
                GestureDetector(
                    onTap: () => Get.back(),
                    child:
                        Icon(Icons.close_rounded, color: C.textSub, size: 18)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                _pinField('New PIN (4 digits)', pin1),
                const SizedBox(height: 12),
                _pinField('Confirm PIN', pin2),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () {
                    if (pin1.text.length == 4 && pin1.text == pin2.text) {
                      ctrl.savePin(pin1.text);
                      Get.back();
                    } else {
                      Get.snackbar(
                          'Error',
                          pin1.text.length != 4
                              ? 'PIN must be 4 digits'
                              : 'PINs do not match',
                          backgroundColor: C.card,
                          colorText: AppColors.red);
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: const Color(0xFF9B59B6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('Set PIN',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _pinField(String label, TextEditingController ctrl) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          obscureText: true,
          maxLength: 4,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(color: C.text, fontSize: 20, letterSpacing: 8),
          decoration: InputDecoration(
            counterText: '',
            hintText: '••••',
            hintStyle:
                TextStyle(color: C.textMuted, fontSize: 20, letterSpacing: 8),
            filled: true,
            fillColor: C.bg,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: C.cardBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: C.cardBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    const BorderSide(color: Color(0xFF9B59B6), width: 1.5)),
          ),
        ),
      ]);
}

// ═══════════════════════════════════════════════════════════════════════════════
//  7. About
// ═══════════════════════════════════════════════════════════════════════════════

class _AboutSection extends StatelessWidget {
  _AboutSection();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<SettingsController>();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(
        title: 'About',
        subtitle: 'App info and acknowledgements',
        icon: Icons.info_rounded,
        color: C.textSub,
      ),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(children: [
          Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Image.asset("assets/logo.png"),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Posora',
                      style: TextStyle(
                          color: C.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w800)),
                  Text(ctrl.appVersion,
                      style: TextStyle(color: C.textSub, fontSize: 12)),
                  Text('Point of Sale for Pakistani Businesses',
                      style: TextStyle(color: C.textMuted, fontSize: 11)),
                ])),
          ]),
          const SizedBox(height: 16),
          Divider(color: C.cardBorder, height: 1),
          const SizedBox(height: 12),
          ...[
            ('📦', 'Built by', 'Mellitron Tech'),
            ('🗄', 'Database', 'SQLite (local, no cloud)'),
            ('🔒', 'Privacy', 'All data stays on your device'),
            ('📱', 'Platform', 'Windows · macOS · Linux · Android · iOS'),
          ].map((item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Text(item.$1, style: const TextStyle(fontSize: 14)),
                  const SizedBox(width: 10),
                  Text(item.$2,
                      style: TextStyle(color: C.textSub, fontSize: 12)),
                  const Spacer(),
                  Text(item.$3,
                      style: TextStyle(
                          color: C.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                ]),
              )),
        ]),
      ),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Shared helpers
// ═══════════════════════════════════════════════════════════════════════════════

Widget _label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(text,
          style: TextStyle(
              color: C.textSub, fontSize: 11, fontWeight: FontWeight.w600)),
    );

Widget _field(
  String label,
  TextEditingController ctrl, {
  String hint = '',
  TextInputType type = TextInputType.text,
  int maxLines = 1,
}) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(label),
      const SizedBox(height: 5),
      TextField(
        controller: ctrl,
        keyboardType: type,
        maxLines: maxLines,
        style: TextStyle(color: C.text, fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: C.textMuted, fontSize: 13),
          filled: true,
          fillColor: C.bg,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: C.cardBorder)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: C.cardBorder)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: AppColors.primary, width: 1.5)),
        ),
      ),
    ]);

Widget _saveBtn(String label, VoidCallback onTap) => GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.check_rounded, color: Colors.white, size: 15),
          const SizedBox(width: 7),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
        ]),
      ),
    );

Widget _toggleRow(
  String title,
  String sub,
  IconData icon,
  bool value,
  ValueChanged<bool> onChanged,
) =>
    Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: C.cardBorder),
      ),
      child: Row(children: [
        Icon(icon, size: 16, color: C.textSub),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  color: C.text, fontSize: 13, fontWeight: FontWeight.w500)),
          Text(sub, style: TextStyle(color: C.textMuted, fontSize: 11)),
        ])),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: AppColors.green,
          inactiveTrackColor: C.cardBorder,
        ),
      ]),
    );

Widget _numStepper({
  required int value,
  required VoidCallback onDec,
  required VoidCallback onInc,
  String suffix = '',
}) =>
    Row(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        onTap: onDec,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: C.cardBorder)),
          child: Icon(Icons.remove_rounded, color: C.textSub, size: 14),
        ),
      ),
      Container(
        width: 56,
        alignment: Alignment.center,
        child: Text('$value$suffix',
            style: TextStyle(
                color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
      ),
      GestureDetector(
        onTap: onInc,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: C.cardBorder)),
          child: Icon(Icons.add_rounded, color: C.textSub, size: 14),
        ),
      ),
    ]);
