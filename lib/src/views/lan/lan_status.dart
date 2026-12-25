// lib/src/views/lan/lan_status.dart
// Small status chip for the sidebar and a red banner when an extra PC has
// lost the main PC.

import 'package:flutter/material.dart';

import 'package:posora/lan/lan_config.dart';
import 'package:posora/lan/lan_server.dart';
import 'package:posora/lan/remote_database.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

/// "● Main PC · 2 connected"  /  "● Connected to main PC"  (nothing when alone)
class LanStatusChip extends StatelessWidget {
  const LanStatusChip({super.key});

  @override
  Widget build(BuildContext context) {
    final cfg = LanConfig.instance;
    if (cfg.isStandalone) return const SizedBox.shrink();

    Widget row(Color c, String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
          child: Row(children: [
            Icon(Icons.circle, size: 8, color: c),
            const SizedBox(width: 8),
            Expanded(
              child: Text(t,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: C.textSub, fontSize: 11)),
            ),
          ]),
        );

    if (cfg.isHost) {
      return ValueListenableBuilder<Set<String>>(
        valueListenable: LanServer.instance.onlineDevices,
        builder: (_, online, __) => row(
            LanServer.instance.running ? AppColors.green : AppColors.red,
            LanServer.instance.running
                ? 'Main PC · ${online.length} connected'
                : 'Sharing is off'),
      );
    }
    return ValueListenableBuilder<LanLinkState>(
      valueListenable: LanClient.instance.state,
      builder: (_, st, __) => st == LanLinkState.connected
          ? row(AppColors.green, 'Connected to main PC')
          : row(AppColors.orange, 'Reconnecting…'),
    );
  }
}

/// Red bar across the top of the app while an extra PC cannot see the main PC.
class LanOfflineBanner extends StatelessWidget {
  const LanOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!LanConfig.instance.isClient) return const SizedBox.shrink();
    return ValueListenableBuilder<LanLinkState>(
      valueListenable: LanClient.instance.state,
      builder: (_, st, __) {
        if (st == LanLinkState.connected) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          color: const Color(0xFFB3261E),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
          child: const Row(children: [
            Icon(Icons.wifi_off_rounded, size: 16, color: Colors.white),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                  'Cannot reach the main PC — sales will not save until it is back. Trying again…',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
          ]),
        );
      },
    );
  }
}
