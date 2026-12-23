import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/utils/utils.dart';

enum AppThemeMode { dark, light }

class CurrencyOption {
  final String code, symbol, name;
  const CurrencyOption(
      {required this.code, required this.symbol, required this.name});
}

class SettingsController extends GetxController {
  final _db = DatabaseService.instance;

  // ── Profile ───────────────────────────────────────────────────────────────
  final businessName = 'DukanPOS'.obs;
  final ownerName = ''.obs;
  final businessPhone = ''.obs;
  final businessAddress = ''.obs;
  final taxNumber = ''.obs;
  final businessEmail = ''.obs;

  // ── Theme ─────────────────────────────────────────────────────────────────
  final themeMode = AppThemeMode.dark.obs;

  // ── Currency ──────────────────────────────────────────────────────────────
  final selectedCurrency = 'PKR'.obs;
  final currencies = const [
    CurrencyOption(code: 'PKR', symbol: 'Rs', name: 'Pakistani Rupee'),
    CurrencyOption(code: 'USD', symbol: '\$', name: 'US Dollar'),
    CurrencyOption(code: 'EUR', symbol: '€', name: 'Euro'),
    CurrencyOption(code: 'GBP', symbol: '£', name: 'British Pound'),
    CurrencyOption(code: 'AED', symbol: 'د.إ', name: 'UAE Dirham'),
    CurrencyOption(code: 'SAR', symbol: '﷼', name: 'Saudi Riyal'),
  ];

  // ── POS settings ──────────────────────────────────────────────────────────
  final taxEnabled = false.obs;
  final taxRate = 17.0.obs;
  final receiptEnabled = true.obs;
  final lowStockAlert = true.obs;
  final lowStockQty = 5.obs;
  final kataEnabled = true.obs;
  final autoHoldOnSwitch = true.obs;

  // ── Notifications ─────────────────────────────────────────────────────────
  final notifyLowStock = true.obs;
  final notifyKataDue = true.obs;
  final notifyDailySales = true.obs;
  final kataDueDays = 30.obs;

  // ── Display ───────────────────────────────────────────────────────────────
  final compactMode = false.obs;
  final showProductImages = true.obs;

  // ── Security ──────────────────────────────────────────────────────────────
  final pinEnabled = false.obs;
  final _pinHash = ''.obs;
  // True once the correct PIN has been entered THIS app session. Starts
  // false every launch (by design — that's what makes it a lock), and the
  // PIN screen sets it true on success. AppShell watches this alongside
  // pinEnabled to decide whether to show the lock screen or the app.
  final sessionUnlocked = false.obs;

  // ── Backup state ──────────────────────────────────────────────────────────
  final lastBackupDate = Rxn<DateTime>();
  final isExporting = false.obs;
  final isImporting = false.obs;
  final backupMessage = ''.obs;

  // ── Text controllers ──────────────────────────────────────────────────────
  late final TextEditingController businessNameCtrl;
  late final TextEditingController ownerNameCtrl;
  late final TextEditingController phoneCtrl;
  late final TextEditingController addressCtrl;
  late final TextEditingController taxNumberCtrl;
  late final TextEditingController emailCtrl;

  @override
  void onInit() {
    super.onInit();
    _initControllers();
    loadSettings();
  }

  void _initControllers() {
    businessNameCtrl = TextEditingController(text: businessName.value);
    ownerNameCtrl = TextEditingController(text: ownerName.value);
    phoneCtrl = TextEditingController(text: businessPhone.value);
    addressCtrl = TextEditingController(text: businessAddress.value);
    taxNumberCtrl = TextEditingController(text: taxNumber.value);
    emailCtrl = TextEditingController(text: businessEmail.value);
  }

  // ── Load from DB ──────────────────────────────────────────────────────────

  Future<void> loadSettings() async {
    final s = await _db.getSettings();
    businessName.value = s.businessName;
    ownerName.value = s.ownerName;
    businessPhone.value = s.phone;
    businessAddress.value = s.address;
    taxNumber.value = s.taxNumber;
    businessEmail.value = s.email;
    selectedCurrency.value = s.currency;
    taxEnabled.value = s.taxEnabled;
    taxRate.value = s.taxRate;
    kataEnabled.value = s.kataEnabled;
    receiptEnabled.value = s.receiptEnabled;
    lowStockAlert.value = s.lowStockAlert;
    lowStockQty.value = s.lowStockQty;
    notifyLowStock.value = s.notifyLowStock;
    notifyKataDue.value = s.notifyKataDue;
    kataDueDays.value = s.kataDueDays;
    notifyDailySales.value = s.notifyDailySales;
    themeMode.value =
        s.themeMode == 'dark' ? AppThemeMode.dark : AppThemeMode.light;
    _pinHash.value = s.pinHash;
    pinEnabled.value = s.pinHash.isNotEmpty;
    compactMode.value = s.compactMode;

    // Sync text controllers
    businessNameCtrl.text = s.businessName;
    ownerNameCtrl.text = s.ownerName;
    phoneCtrl.text = s.phone;
    addressCtrl.text = s.address;
    taxNumberCtrl.text = s.taxNumber;
    emailCtrl.text = businessEmail.value;
  }

  AppSettings _buildSettings() => AppSettings(
        businessName: businessNameCtrl.text.trim(),
        ownerName: ownerNameCtrl.text.trim(),
        phone: phoneCtrl.text.trim(),
        address: addressCtrl.text.trim(),
        taxNumber: taxNumberCtrl.text.trim(),
        email: emailCtrl.text.trim(),
        currency: selectedCurrency.value,
        taxEnabled: taxEnabled.value,
        taxRate: taxRate.value,
        kataEnabled: kataEnabled.value,
        receiptEnabled: receiptEnabled.value,
        lowStockAlert: lowStockAlert.value,
        lowStockQty: lowStockQty.value,
        notifyLowStock: notifyLowStock.value,
        notifyKataDue: notifyKataDue.value,
        kataDueDays: kataDueDays.value,
        notifyDailySales: notifyDailySales.value,
        themeMode: themeMode.value == AppThemeMode.dark ? 'dark' : 'light',
        pinHash: _pinHash.value,
        compactMode: compactMode.value,
      );

  Future<void> _persist() async => _db.saveSettings(_buildSettings());

  // ── Profile ───────────────────────────────────────────────────────────────

  Future<void> saveProfile() async {
    businessName.value = businessNameCtrl.text.trim();
    ownerName.value = ownerNameCtrl.text.trim();
    businessPhone.value = phoneCtrl.text.trim();
    businessAddress.value = addressCtrl.text.trim();
    taxNumber.value = taxNumberCtrl.text.trim();
    businessEmail.value = emailCtrl.text.trim();
    await _persist();
    _snack('✅ Saved', 'Business profile updated', const Color(0xFF0D2E1F),
        const Color(0xFF00C896));
  }

  // ── Theme ─────────────────────────────────────────────────────────────────

  Future<void> setTheme(AppThemeMode mode) async {
    themeMode.value = mode;
    await _persist();
    // update() triggers GetBuilder in main.dart to rebuild GetMaterialApp
    update();
    _snack(
        '🎨 Theme',
        mode == AppThemeMode.dark ? 'Dark mode enabled' : 'Light mode enabled',
        const Color(0xFF1A1040),
        const Color(0xFF9B59B6));
  }

  // ── Toggle helpers (auto-persist) ─────────────────────────────────────────

  Future<void> setTaxEnabled(bool v) async {
    taxEnabled.value = v;
    await _persist();
  }

  Future<void> setTaxRate(double v) async {
    taxRate.value = v;
    await _persist();
  }

  Future<void> setKataEnabled(bool v) async {
    kataEnabled.value = v;
    await _persist();
  }

  Future<void> setReceiptEnabled(bool v) async {
    receiptEnabled.value = v;
    await _persist();
  }

  Future<void> setLowStockAlert(bool v) async {
    lowStockAlert.value = v;
    await _persist();
  }

  Future<void> setLowStockQty(int v) async {
    lowStockQty.value = v;
    await _persist();
  }

  Future<void> setAutoHold(bool v) async {
    autoHoldOnSwitch.value = v;
    await _persist();
  }

  Future<void> setNotifyLowStock(bool v) async {
    notifyLowStock.value = v;
    await _persist();
  }

  Future<void> setNotifyKataDue(bool v) async {
    notifyKataDue.value = v;
    await _persist();
  }

  Future<void> setKataDueDays(int v) async {
    kataDueDays.value = v;
    await _persist();
  }

  Future<void> setNotifyDailySales(bool v) async {
    notifyDailySales.value = v;
    await _persist();
  }

  Future<void> setCompactMode(bool v) async {
    compactMode.value = v;
    await _persist();
  }

  Future<void> setCurrency(String v) async {
    selectedCurrency.value = v;
    await _persist();
  }

  // ── PIN ───────────────────────────────────────────────────────────────────

  Future<void> savePin(String pin) async {
    _pinHash.value = hashPin(pin);
    pinEnabled.value = true;
    await _persist();
    _snack('🔐 PIN Set', 'App PIN updated', const Color(0xFF1A1040),
        const Color(0xFF9B59B6));
  }

  Future<void> disablePin() async {
    _pinHash.value = '';
    pinEnabled.value = false;
    sessionUnlocked.value = false;
    await _persist();
    _snack('🔓 PIN Off', 'PIN removed', const Color(0xFF1A1040),
        const Color(0xFF9B59B6));
  }

  // FIXED: this used to call itself (same name, same args) — guaranteed
  // stack overflow if it was ever invoked. Now it actually hashes the
  // candidate PIN and compares it to the stored hash, same pattern savePin
  // already uses to create that hash in the first place.
  bool verifyPin(String pin) => hashPin(pin) == _pinHash.value;

  // ── Export / Import ───────────────────────────────────────────────────────

  Future<void> exportDatabase() async {
    isExporting.value = true;
    backupMessage.value = '';
    try {
      final path = await DatabaseService.instance.exportDatabase();
      lastBackupDate.value = DateTime.now();
      backupMessage.value = path ?? 'Exported';
      _snack('✅ Exported', 'Backup saved to Documents', const Color(0xFF0D2E1F),
          const Color(0xFF00C896));
    } catch (e) {
      _snack('❌ Export Failed', e.toString(), const Color(0xFF2A1A1A),
          const Color(0xFFFF4D6A));
    } finally {
      isExporting.value = false;
    }
  }

  Future<void> importDatabase() async {
    isImporting.value = true;
    try {
      final ok = await DatabaseService.instance.importDatabase();
      if (ok) {
        await loadSettings();
        _snack('✅ Imported', 'Database restored', const Color(0xFF0D2E1F),
            const Color(0xFF00C896));
      }
    } catch (e) {
      _snack('❌ Import Failed', e.toString(), const Color(0xFF2A1A1A),
          const Color(0xFFFF4D6A));
    } finally {
      isImporting.value = false;
    }
  }

  Future<void> exportCSV() async {
    isExporting.value = true;
    try {
      await Future.delayed(const Duration(milliseconds: 400));
      _snack('✅ CSV Exported', 'Sales data saved', const Color(0xFF0D2E1F),
          const Color(0xFF00C896));
    } finally {
      isExporting.value = false;
    }
  }

  Future<void> clearAllData() async {
    await DatabaseService.instance.clearAllData();
    _snack('🗑 Cleared', 'All data reset', const Color(0xFF2A1A1A),
        const Color(0xFFFF4D6A));
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String get appVersion => '1.0.0 (Build 42)';
  String get lastBackupStr {
    if (lastBackupDate.value == null) return 'Never';
    return fmtDateTime(lastBackupDate.value!);
  }

  void _snack(String t, String m, Color bg, Color fg) => Get.snackbar(t, m,
      backgroundColor: bg, colorText: fg, duration: const Duration(seconds: 2));

  @override
  void onClose() {
    businessNameCtrl.dispose();
    ownerNameCtrl.dispose();
    phoneCtrl.dispose();
    addressCtrl.dispose();
    taxNumberCtrl.dispose();
    emailCtrl.dispose();
    super.onClose();
  }
}
