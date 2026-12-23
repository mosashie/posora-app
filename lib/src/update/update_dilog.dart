// lib/src/views/update/update_dialog.dart

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:posora/src/services/version_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) {
  return showDialog(
    context: context,
    barrierDismissible: true,
    builder: (_) => _UpdateDialog(info: info),
  );
}

class _UpdateDialog extends StatelessWidget {
  final UpdateInfo info;
  _UpdateDialog({required this.info});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 380,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.cardBorder),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.system_update_rounded,
                color: AppColors.primary, size: 26),
          ),
          const SizedBox(height: 16),
          Text('Update Available',
              style: TextStyle(
                  color: C.text, fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
              'Version ${info.latestVersion} is out — you\'re on ${info.currentVersion}.',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.textSub, fontSize: 13)),
          if (info.releaseNotes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: C.bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(info.releaseNotes,
                  style: TextStyle(color: C.textSub, fontSize: 12)),
            ),
          ],
          const SizedBox(height: 20),
          if (info.hasDownloadLink) ...[
            GestureDetector(
              onTap: () async {
                final uri = Uri.tryParse(info.downloadUrl);
                if (uri != null) await launchUrl(uri);
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10)),
                child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.download_rounded,
                          color: Colors.white, size: 16),
                      SizedBox(width: 8),
                      Text('Download Update',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)),
                    ]),
              ),
            ),
            const SizedBox(height: 10),
          ] else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.orange.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(children: [
                const Icon(Icons.info_outline_rounded,
                    size: 15, color: AppColors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'Contact Mellitron Tech to get the latest installer.',
                      style: TextStyle(color: C.textSub, fontSize: 12)),
                ),
              ]),
            ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('Remind me later',
                  style: TextStyle(color: C.textMuted, fontSize: 12)),
            ),
          ),
        ]),
      ),
    );
  }
}
