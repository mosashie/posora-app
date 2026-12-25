// lib/src/views/lan/lan_settings_section.dart
//
// Settings → Multi-PC. Three faces:
//   this PC alone     → "Make this the main PC" / "Connect to a main PC"
//   main PC           → address + pairing code, list of connected PCs
//   extra PC (client) → who it is connected to, status, disconnect

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/db/database_helper.dart';
import 'package:posora/lan/lan_config.dart';
import 'package:posora/lan/lan_server.dart';
import 'package:posora/lan/remote_database.dart';
import 'package:posora/src/controllers/settings_controller.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/src/views/lan/lan_connect_form.dart';
import 'package:posora/src/views/stock/stock_ui.dart';

class LanSettingsSection extends StatefulWidget {
  const LanSettingsSection({super.key});

  @override
  State<LanSettingsSection> createState() => _LanSettingsSectionState();
}

class _LanSettingsSectionState extends State<LanSettingsSection> {
  final cfg = LanConfig.instance;
  List<String> _addresses = const [];

  @override
  void initState() {
    super.initState();
    LanConfig.localAddresses().then((a) {
      if (mounted) setState(() => _addresses = a);
    });
  }

  void _toast(String t, String m, {bool ok = true}) => Get.snackbar(t, m,
      backgroundColor: ok ? const Color(0xFF0D2E1F) : const Color(0xFF2A1A1A),
      colorText: ok ? AppColors.green : AppColors.red,
      duration: const Duration(seconds: 3));

  Future<void> _makeMain() async {
    await cfg.becomeHost();
    LanServer.instance.storeName =
        () => Get.find<SettingsController>().businessName.value;
    final db = await DatabaseHelper.instance.database;
    await LanServer.instance.start(db);
    if (LanServer.instance.startError != null) {
      _toast('Could not start', LanServer.instance.startError!, ok: false);
    }
    if (mounted) setState(() {});
  }

  Future<void> _stopMain() async {
    final yes = await _confirm('Stop sharing?',
        'Other PCs will lose their connection. You can switch sharing on again later.');
    if (yes != true) return;
    await LanServer.instance.stop();
    await cfg.becomeStandalone();
    if (mounted) setState(() {});
  }

  Future<void> _disconnectClient() async {
    final yes = await _confirm('Use this PC alone?',
        'This PC will stop using the main PC and start its own empty database. The shop\'s data stays on the main PC. Posora closes so you can open it again.');
    if (yes != true) return;
    await cfg.becomeStandalone();
    exit(0);
  }

  Future<bool?> _confirm(String title, String body) => Get.dialog<bool>(
        AlertDialog(
          backgroundColor: C.card,
          title: Text(title, style: TextStyle(color: C.text)),
          content: Text(body, style: TextStyle(color: C.textSub)),
          actions: [
            TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Get.back(result: true),
                child: const Text('Yes')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: cfg.revision,
      builder: (_, __, ___) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(9)),
              child: const Icon(Icons.lan_rounded,
                  size: 18, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Multi-PC (LAN)',
                  style: TextStyle(
                      color: C.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
              Text('Use several PCs in the same shop with the same data',
                  style: TextStyle(color: C.textSub, fontSize: 12)),
            ]),
          ]),
          const SizedBox(height: 14),
          if (cfg.isStandalone) _standalone(),
          if (cfg.isHost) _host(),
          if (cfg.isClient) _client(),
        ],
      ),
    );
  }

  Widget _box({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.cardBorder),
        ),
        child: child,
      );

  // ── this PC alone ─────────────────────────────────────────────────────────
  Widget _standalone() => _box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              'This PC works on its own. To use more than one PC in the shop, choose ONE PC as the main PC (it keeps all the data) and connect the others to it.',
              style: TextStyle(color: C.textSub, fontSize: 12.5)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            sButton('Make this the main PC', _makeMain,
                icon: Icons.dns_rounded, primary: true),
            sButton('Connect this PC to a main PC',
                () => showLanConnectDialog(context),
                icon: Icons.link_rounded),
          ]),
        ]),
      );

  // ── main PC ───────────────────────────────────────────────────────────────
  Widget _host() {
    final server = LanServer.instance;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.circle,
                size: 10,
                color: server.running ? AppColors.green : AppColors.red),
            const SizedBox(width: 8),
            Text(
                server.running
                    ? 'This is the main PC — sharing is ON'
                    : 'Sharing is OFF',
                style: TextStyle(
                    color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
          if (server.startError != null) ...[
            const SizedBox(height: 8),
            Text(server.startError!,
                style: const TextStyle(color: AppColors.red, fontSize: 12)),
          ],
          const SizedBox(height: 14),
          Text('TYPE THIS ON THE OTHER PCs',
              style: TextStyle(
                  color: C.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Row(children: [
            Flexible(
              child: _bigValue(_addresses.isEmpty
                  ? 'no network found'
                  : _addresses.map((a) => '$a:${cfg.port}').join('   ')),
            ),
          ]),
          const SizedBox(height: 14),
          Text('PAIRING CODE',
              style: TextStyle(
                  color: C.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Row(children: [
            _bigValue(cfg.pairingCode),
            const SizedBox(width: 10),
            IconButton(
              tooltip: 'Copy',
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: cfg.pairingCode)),
              icon: Icon(Icons.copy_rounded, size: 18, color: C.textSub),
            ),
            TextButton(
              onPressed: () async {
                await cfg.regeneratePairingCode();
                setState(() {});
              },
              child: const Text('New code'),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
              'The main PC must stay switched on with Posora open while other PCs work. If another PC cannot connect, allow Posora through the Windows Firewall (private network) when Windows asks.',
              style: TextStyle(color: C.textMuted, fontSize: 11.5)),
        ]),
      ),
      const SizedBox(height: 12),
      _box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Connected PCs',
              style: TextStyle(
                  color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ValueListenableBuilder<Set<String>>(
            valueListenable: server.onlineDevices,
            builder: (_, online, __) {
              if (cfg.devices.isEmpty) {
                return Text('No other PC has been connected yet.',
                    style: TextStyle(color: C.textSub, fontSize: 12.5));
              }
              return Column(children: [
                for (final d in cfg.devices)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      Icon(Icons.circle,
                          size: 9,
                          color: online.contains(d.id)
                              ? AppColors.green
                              : C.textMuted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(d.name,
                            style: TextStyle(color: C.text, fontSize: 13)),
                      ),
                      Text(online.contains(d.id) ? 'online' : 'offline',
                          style: TextStyle(color: C.textSub, fontSize: 11.5)),
                      IconButton(
                        tooltip: 'Remove this PC',
                        onPressed: () async {
                          final yes = await _confirm('Remove ${d.name}?',
                              'It will no longer be able to connect unless it is paired again.');
                          if (yes == true) {
                            await server.kick(d.id);
                            setState(() {});
                          }
                        },
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 18, color: AppColors.red),
                      ),
                    ]),
                  ),
              ]);
            },
          ),
        ]),
      ),
      const SizedBox(height: 12),
      sButton('Stop sharing', _stopMain,
          icon: Icons.stop_circle_outlined, color: AppColors.red),
    ]);
  }

  Widget _bigValue(String v) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: C.cardBorder),
        ),
        child: SelectableText(v,
            style: TextStyle(
                color: C.text,
                fontSize: 17,
                letterSpacing: 1.5,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w800)),
      );

  // ── extra PC ──────────────────────────────────────────────────────────────
  Widget _client() => _box(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ValueListenableBuilder<LanLinkState>(
            valueListenable: LanClient.instance.state,
            builder: (_, st, __) {
              final ok = st == LanLinkState.connected;
              return Row(children: [
                Icon(Icons.circle,
                    size: 10, color: ok ? AppColors.green : AppColors.orange),
                const SizedBox(width: 8),
                Text(
                    ok
                        ? 'Connected to the main PC (${cfg.hostAddress})'
                        : 'Reconnecting to ${cfg.hostAddress}…',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
              ]);
            },
          ),
          const SizedBox(height: 6),
          Text('This PC is called "${cfg.deviceName}". All data lives on the main PC.',
              style: TextStyle(color: C.textSub, fontSize: 12.5)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            sButton('Connect to a different main PC',
                () => showLanConnectDialog(context),
                icon: Icons.link_rounded),
            sButton('Use this PC alone', _disconnectClient,
                icon: Icons.link_off_rounded, color: AppColors.red),
          ]),
        ]),
      );
}
