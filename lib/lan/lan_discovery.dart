// lib/lan/lan_discovery.dart
// "Find the main PC for me": broadcasts a question on the local network and
// collects the answers (see LanServer._startDiscovery).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:posora/lan/lan_config.dart';

class FoundMainPc {
  final String address;
  final int port;
  final String name;
  const FoundMainPc(this.address, this.port, this.name);
}

Future<List<FoundMainPc>> findMainPcs(
    {Duration wait = const Duration(seconds: 2)}) async {
  final found = <String, FoundMainPc>{};
  RawDatagramSocket? s;
  try {
    s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    s.broadcastEnabled = true;
    final sub = s.listen((e) {
      if (e != RawSocketEvent.read) return;
      final d = s!.receive();
      if (d == null) return;
      final text = utf8.decode(d.data, allowMalformed: true);
      final parts = text.split('|');
      if (parts.length >= 3 && parts[0] == 'POSORA!') {
        found[d.address.address] = FoundMainPc(
            d.address.address, int.tryParse(parts[2]) ?? LanConfig.defaultPort,
            parts[1]);
      }
    });
    final msg = utf8.encode('POSORA?');
    // The general broadcast, plus each local subnet's own broadcast address
    // (Windows often sends the general one out of one network card only).
    s.send(msg, InternetAddress('255.255.255.255'), LanConfig.discoveryPort);
    for (final ip in await LanConfig.localAddresses()) {
      final o = ip.split('.');
      if (o.length == 4) {
        try {
          s.send(msg, InternetAddress('${o[0]}.${o[1]}.${o[2]}.255'),
              LanConfig.discoveryPort);
        } catch (_) {}
      }
    }
    await Future<void>.delayed(wait);
    await sub.cancel();
  } catch (_) {
    // no network — the list stays empty and the user types the address
  } finally {
    s?.close();
  }
  return found.values.toList();
}
