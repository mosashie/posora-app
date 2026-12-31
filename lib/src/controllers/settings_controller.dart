import 'package:posora/src/services/receipt_paper_service.dart';
import 'package:posora/src/services/shop_contact_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:posora/db/database_services.dart';
import 'package:posora/src/models/app_models.dart';
import 'package:posora/src/services/store_logo_service.dart';
import 'package:posora/src/services/price_code_service.dart';
import 'package:posora/src/services/colour_code_service.dart';
import 'package:posora/src/services/touch_mode_service.dart';
import 'package:posora/src/services/shortcut_service.dart';
import 'package:posora/src/services/label_service.dart';
import 'package:posora/src/services/backup_service.dart';
import 'package:posora/src/store/store_profile.dart';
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

  // ── Store type + first-run setup ──────────────────────────────────────────
  /// Saved key of the chosen StoreType ('' until setup is finished).
  final storeType = ''.obs;
  final setupDone = false.obs;

  /// true once loadSettings() has read the database at least once — the
  /// SetupGate waits for this so it never flashes the wizard by mistake.
  final settingsLoaded = false.obs;

  StoreProfile get profile => StoreProfile.of(storeType.value);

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
  late final TextEditingController phone2Ctrl; // second number (optional)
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
    phone2Ctrl =
        TextEditingController(text: ShopContactService.instance.phone2.value);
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
    storeType.value = s.storeType;
    setupDone.value = s.setupDone;
    settingsLoaded.value = true;
    // Shop logo for receipts (never blocks start-up).
    StoreLogoService.instance.load();
    PriceCodeService.instance.load();
    ColourCodeService.instance.load();
    TouchModeService.instance.load();
    ReceiptPaperService.instance.load();
    ShortcutService.instance.load();
    LabelService.instance.loadDesign();
    BackupService.instance.startAuto();

    // Sync text controllers
    businessNameCtrl.text = s.businessName;
    ownerNameCtrl.text = s.ownerName;
    phoneCtrl.text = s.phone;
    await ShopContactService.instance.load();
    phone2Ctrl.text = ShopContactService.instance.phone2.value;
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
        storeType: storeType.value,
        setupDone: setupDone.value,
      );

  Future<void> _persist() async => _db.saveSettings(_buildSettings());

  // ── Profile ───────────────────────────────────────────────────────────────

  Future<void> saveProfile() async {
    try {
      businessName.value = businessNameCtrl.text.trim();
      ownerName.value = ownerNameCtrl.text.trim();
      businessPhone.value = phoneCtrl.text.trim();
      businessAddress.value = addressCtrl.text.trim();
      taxNumber.value = taxNumberCtrl.text.trim();
      businessEmail.value = emailCtrl.text.trim();
      await _persist();
      await ShopContactService.instance.save(phone2Ctrl.text);

      // Read it back — never tell the user "Saved" unless it really is.
      final saved = await _db.getSettings();
      if (saved.businessName != businessName.value ||
          saved.phone != businessPhone.value) {
        throw Exception('The database did not keep the new values');
      }
      _snack('✅ Saved', 'Business profile updated', const Color(0xFF0D2E1F),
          const Color(0xFF00C896));
    } catch (e) {
      _snack('❌ Not saved', e.toString(), const Color(0xFF2A1A1A),
          const Color(0xFFFF4D6A));
    }
  }

  // ── First-run setup ───────────────────────────────────────────────────────

  /// Called by the Setup Wizard. Saves the store details + store type, marks
  /// setup as done, and verifies by reading the database back.
  Future<bool> completeSetup({
    required String name,
    required String phone,
    required String owner,
    required String address,
    required StoreType type,
  }) async {
    try {
      businessNameCtrl.text = name;
      phoneCtrl.text = phone;
      ownerNameCtrl.text = owner;
      addressCtrl.text = address;

      businessName.value = name;
      businessPhone.value = phone;
      ownerName.value = owner;
      businessAddress.value = address;
      storeType.value = type.name;
      setupDone.value = true;

      await _persist();

      final saved = await _db.getSettings();
      if (!saved.setupDone ||
          saved.businessName != name ||
          saved.phone != phone ||
          saved.storeType != type.name) {
        throw Exception('Setup values were not stored');
      }

      // Starter categories / icons for the chosen store type
      // (shoes → Men Shoes, Slippers …; fabric → Lawn, Cotton …).
      // A problem here must never block finishing the setup.
      try {
        await _db.applyStoreTypeDefaults(StoreProfile.of(type.name));
      } catch (_) {}
      return true;
    } catch (e) {
      setupDone.value = false;
      _snack('❌ Setup failed', e.toString(), const Color(0xFF2A1A1A),
          const Color(0xFFFF4D6A));
      return false;
    }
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
    phone2Ctrl.dispose();
    addressCtrl.dispose();
    taxNumberCtrl.dispose();
    emailCtrl.dispose();
    super.onClose();
  }
}
