// lib/src/services/version_service.dart
//
// Checks whether a newer version has been published — NO Firebase/Firestore.
// It downloads one tiny JSON file from any web address you control (your
// Mellitron Tech website, GitHub raw, etc.) using plain dart:io.
//
// ── What to host (file name is up to you, e.g. posora-latest.json) ───────
// {
//   "latestVersion": "1.2.0",
//   "downloadUrl":   "",            // empty → app says "contact us"
//   "releaseNotes":  "What's new"   // optional
// }
//
// Put its public URL in [updateInfoUrl] below. While it is empty (or the
// shop is offline / the file is unreachable) the check silently does
// nothing — it can never block or interrupt the app.

import 'dart:convert';
import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';

class UpdateInfo {
  final bool available;
  final String currentVersion;
  final String latestVersion;
  final String downloadUrl;
  final String releaseNotes;

  const UpdateInfo({
    required this.available,
    required this.currentVersion,
    required this.latestVersion,
    this.downloadUrl = '',
    this.releaseNotes = '',
  });

  bool get hasDownloadLink => downloadUrl.trim().isNotEmpty;
}

class VersionService {
  VersionService._();
  static final VersionService instance = VersionService._();

  /// ⬇️ Put the public https address of your JSON file here.
  static const String updateInfoUrl =
      'https://github.com/mosashie/posora-app/releases/latest/download/posora-latest.json';

  Future<UpdateInfo?> check() async {
    if (updateInfoUrl.isEmpty) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final info = await PackageInfo.fromPlatform();
      final current = info.version; // e.g. "1.1.0" (ignores +buildNumber)

      final req = await client.getUrl(Uri.parse(updateInfoUrl));
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;

      final latest = (data['latestVersion'] as String? ?? '').trim();
      if (latest.isEmpty) return null;

      return UpdateInfo(
        available: _isNewerVersion(latest, current),
        currentVersion: current,
        latestVersion: latest,
        downloadUrl: (data['downloadUrl'] as String? ?? '').trim(),
        releaseNotes: (data['releaseNotes'] as String? ?? '').trim(),
      );
    } catch (_) {
      return null; // offline, bad JSON, timeout… never bother the user
    } finally {
      client.close();
    }
  }

  /// Numeric comparison ("1.10.0" > "1.9.0"), not string comparison.
  bool _isNewerVersion(String latest, String current) {
    final l = _parse(latest);
    final c = _parse(current);
    for (var i = 0; i < 3; i++) {
      if (l[i] != c[i]) return l[i] > c[i];
    }
    return false;
  }

  List<int> _parse(String v) {
    final core = v.split('+').first;
    final parts = core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    while (parts.length < 3) {
      parts.add(0);
    }
    return parts;
  }
}
