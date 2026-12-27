// lib/src/views/settings/backup_panel.dart
//
// Settings → Data & Backup: full backup of the shop's data (one file),
// automatic backups, a second copy folder (USB / cloud) and safe restore.

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:posora/lan/lan_config.dart';
import 'package:posora/src/services/backup_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';
import 'package:posora/utils/utils.dart';

class BackupPanel extends StatelessWidget {
  const BackupPanel({super.key});

  BackupService get svc => BackupService.instance;

  void _toast(String t, String m, {bool ok = true}) => Get.snackbar(t, m,
      backgroundColor: ok ? const Color(0xFF0D2E1F) : const Color(0xFF2A1A1A),
      colorText: ok ? AppColors.green : AppColors.red,
      duration: const Duration(seconds: 4));

  static String _size(int b) {
    if (b >= 1024 * 1024) return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(b / 1024).toStringAsFixed(0)} KB';
  }

  Future<void> _backupNow() async {
    final path = await svc.backupNow();
    if (path == null) {
      _toast('Backup failed', 'Could not create the backup file.', ok: false);
    } else {
      _toast('✅ Backup saved', path);
    }
  }

  Future<void> _pickAndRestore() async {
    final r = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['db'],
        dialogTitle: 'Choose a Posora backup file');
    final path = r?.files.single.path;
    if (path == null) return;
    await _restore(File(path));
  }

  Future<void> _restore(File file) async {
    final yes = await Get.dialog<bool>(AlertDialog(
      backgroundColor: C.card,
      title: Text('Restore this backup?',
          style: TextStyle(color: C.text, fontSize: 16)),
      content: SizedBox(
        width: 380,
        child: Text(
            'ALL current data (sales, products, customers, users) will be '
            'replaced by the data in:\n\n${file.path.split(Platform.pathSeparator).last}\n\n'
            'A safety copy of the current data is saved first. '
            'Posora will close afterwards — open it again to continue.',
            style: TextStyle(color: C.textSub, fontSize: 13)),
      ),
      actions: [
        TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel')),
        ElevatedButton(
            onPressed: () => Get.back(result: true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: Colors.white),
            child: const Text('Restore')),
      ],
    ));
    if (yes != true) return;

    final err = await svc.restore(file);
    if (err != null) {
      _toast('Restore failed', err, ok: false);
      return;
    }
    await Get.dialog(
        AlertDialog(
          backgroundColor: C.card,
          title: Text('✅ Backup restored',
              style: TextStyle(color: C.text, fontSize: 16)),
          content: Text(
              'Posora must close now. Open it again to see the restored data.',
              style: TextStyle(color: C.textSub, fontSize: 13)),
          actions: [
            ElevatedButton(
                onPressed: () => exit(0),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white),
                child: const Text('Close Posora')),
          ],
        ),
        barrierDismissible: false);
  }

  Future<void> _chooseExtra() async {
    final dir = await FilePicker.platform
        .getDirectoryPath(dialogTitle: 'Choose a folder (USB stick or cloud folder)');
    if (dir == null) return;
    await svc.setExtraFolder(dir);
    _toast('Extra copy folder set', dir);
  }

  Widget _btn(String label, IconData icon, Color color, VoidCallback? onTap,
          {bool filled = false}) =>
      GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: filled ? color : color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: color.withOpacity(filled ? 1 : 0.4)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: filled ? Colors.white : color),
              const SizedBox(width: 7),
              Text(label,
                  style: TextStyle(
                      color: filled ? Colors.white : color,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (LanConfig.instance.isClient) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: C.cardBorder),
        ),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, color: C.textSub, size: 18),
          const SizedBox(width: 10),
          Expanded(
              child: Text(
                  'This is an extra PC. The shop\'s data lives on the main PC, '
                  'so backups are made and restored there.',
                  style: TextStyle(color: C.textSub, fontSize: 12))),
        ]),
      );
    }

    return Obx(() {
      final last = svc.lastBackup;
      final busy = svc.busy.value;
      final extra = svc.extraFolder.value;
      final list = svc.backups.take(6).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Last backup
        Container(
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
                color: (last == null ? AppColors.orange : AppColors.green)
                    .withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                  last == null
                      ? Icons.warning_amber_rounded
                      : Icons.cloud_done_rounded,
                  color: last == null ? AppColors.orange : AppColors.green,
                  size: 18),
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Last Backup',
                  style: TextStyle(
                      color: C.textSub,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
              Text(last == null ? 'Never — press "Back up now"' : fmtDateTime(last),
                  style: TextStyle(
                      color: C.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ]),
            const Spacer(),
            Text('${svc.backups.length} saved',
                style: TextStyle(color: C.textMuted, fontSize: 11)),
          ]),
        ),
        const SizedBox(height: 14),

        // Actions
        Wrap(spacing: 10, runSpacing: 10, children: [
          _btn(busy ? 'Working...' : 'Back up now', Icons.save_alt_rounded,
              AppColors.primary, busy ? null : _backupNow,
              filled: true),
          _btn('Restore from backup...', Icons.settings_backup_restore_rounded,
              AppColors.orange, busy ? null : _pickAndRestore),
          _btn('Open backup folder', Icons.folder_open_rounded, AppColors.green,
              svc.openFolder),
        ]),
        const SizedBox(height: 14),

        // Automatic
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: C.cardBorder),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Automatic backup',
                        style: TextStyle(
                            color: C.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                    Text(
                        'When Posora starts, and about every hour while '
                        'something has changed.',
                        style: TextStyle(color: C.textSub, fontSize: 11)),
                  ])),
              Switch(
                  value: svc.autoEnabled.value,
                  activeColor: AppColors.primary,
                  onChanged: svc.setAuto),
            ]),
            Divider(color: C.cardBorder, height: 22),
            Text('Extra copy (USB stick or cloud folder)',
                style: TextStyle(
                    color: C.text, fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(
                'Every backup is also copied here, so one broken PC or '
                'drive never loses your data.',
                style: TextStyle(color: C.textSub, fontSize: 11)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                  child: Text(extra.isEmpty ? 'Not set' : extra,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: extra.isEmpty ? C.textMuted : C.text,
                          fontSize: 12))),
              TextButton(onPressed: _chooseExtra, child: const Text('Choose...')),
              if (extra.isNotEmpty)
                TextButton(
                    onPressed: () => svc.setExtraFolder(''),
                    child: const Text('Remove')),
            ]),
            if (svc.extraError.value.isNotEmpty)
              Text(svc.extraError.value,
                  style: const TextStyle(color: AppColors.red, fontSize: 11)),
          ]),
        ),

        if (list.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('Recent backups',
              style: TextStyle(
                  color: C.textSub, fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: C.cardBorder),
            ),
            child: Column(children: [
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0) Divider(color: C.cardBorder, height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  child: Row(children: [
                    Expanded(
                        child: Text(fmtDateTime(list[i].time),
                            style: TextStyle(color: C.text, fontSize: 12))),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                          color: C.bg,
                          borderRadius: BorderRadius.circular(5)),
                      child: Text(list[i].kind,
                          style: TextStyle(color: C.textSub, fontSize: 10)),
                    ),
                    const SizedBox(width: 10),
                    Text(_size(list[i].bytes),
                        style: TextStyle(color: C.textMuted, fontSize: 11)),
                    IconButton(
                      tooltip: 'Restore this backup',
                      onPressed: busy ? null : () => _restore(list[i].file),
                      icon: const Icon(Icons.settings_backup_restore_rounded,
                          size: 18, color: AppColors.orange),
                    ),
                  ]),
                ),
              ],
            ]),
          ),
        ],
      ]);
    });
  }
}
