// lib/src/views/settings/shortcuts_section.dart
//
// Settings → POS Settings → Keyboard shortcuts.
// Press "Change", then press the new key.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:posora/src/services/shortcut_service.dart';
import 'package:posora/src/theme/ai_app_theme.dart';

class PosShortcutsSection extends StatelessWidget {
  const PosShortcutsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final svc = ShortcutService.instance;
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: C.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.keyboard_rounded, size: 16, color: C.textSub),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Keyboard shortcuts',
                    style: TextStyle(
                        color: C.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
                Text(
                    'Work on the POS screen when the cursor is not in a typing '
                    'box (hold Alt to use them inside a typing box). Saved on '
                    'this computer only.',
                    style: TextStyle(color: C.textMuted, fontSize: 11)),
              ])),
          TextButton(
              onPressed: svc.resetAll, child: const Text('Reset to default')),
        ]),
        const SizedBox(height: 8),
        Obx(() => Column(children: [
              for (final a in PosAction.values) _row(context, svc, a),
            ])),
      ]),
    );
  }

  Widget _row(BuildContext context, ShortcutService svc, PosAction a) {
    final isDefault = svc.keys[a] == ShortcutService.defaults[a];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Text(ShortcutService.title(a),
                  style: TextStyle(color: C.text, fontSize: 12.5)),
              Text(ShortcutService.subtitle(a),
                  style: TextStyle(color: C.textMuted, fontSize: 10.5)),
            ])),
        Container(
          constraints: const BoxConstraints(minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.primary.withOpacity(0.5)),
          ),
          child: Text(svc.labelOf(a),
              style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
            onPressed: () => _capture(context, svc, a),
            child: const Text('Change')),
        SizedBox(
          width: 34,
          child: isDefault
              ? null
              : IconButton(
                  tooltip: 'Back to ${ShortcutService.label(ShortcutService.defaults[a]!)}',
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  onPressed: () =>
                      svc.set(a, ShortcutService.defaults[a]!).then((msg) {
                    if (msg != null) _warn(msg);
                  }),
                ),
        ),
      ]),
    );
  }

  void _warn(String msg) => Get.snackbar('Shortcut', msg,
      backgroundColor: const Color(0xFF2A1E00),
      colorText: const Color(0xFFFFB020),
      duration: const Duration(seconds: 3));

  Future<void> _capture(
      BuildContext context, ShortcutService svc, PosAction a) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _CaptureDialog(
        action: a,
        onKey: (k) async {
          final msg = await svc.set(a, k);
          if (msg == null) {
            if (ctx.mounted) Navigator.of(ctx).pop();
          }
          return msg;
        },
      ),
    );
  }
}

class _CaptureDialog extends StatefulWidget {
  final PosAction action;
  final Future<String?> Function(LogicalKeyboardKey) onKey;
  const _CaptureDialog({required this.action, required this.onKey});
  @override
  State<_CaptureDialog> createState() => _CaptureDialogState();
}

class _CaptureDialogState extends State<_CaptureDialog> {
  final _node = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _node.requestFocus();
    });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Focus(
        focusNode: _node,
        onKeyEvent: (n, e) {
          if (e is! KeyDownEvent) return KeyEventResult.handled;
          final k = e.logicalKey;
          if (k == LogicalKeyboardKey.escape) {
            Navigator.of(context).pop();
            return KeyEventResult.handled;
          }
          // modifier keys alone are not a shortcut
          if (k == LogicalKeyboardKey.shiftLeft ||
              k == LogicalKeyboardKey.shiftRight ||
              k == LogicalKeyboardKey.altLeft ||
              k == LogicalKeyboardKey.altRight ||
              k == LogicalKeyboardKey.controlLeft ||
              k == LogicalKeyboardKey.controlRight ||
              k == LogicalKeyboardKey.metaLeft ||
              k == LogicalKeyboardKey.metaRight) {
            return KeyEventResult.handled;
          }
          widget.onKey(k).then((msg) {
            if (mounted && msg != null) setState(() => _error = msg);
          });
          return KeyEventResult.handled;
        },
        child: Container(
          width: 340,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.cardBorder)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(ShortcutService.title(widget.action),
                style: TextStyle(
                    color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Icon(Icons.keyboard_rounded, size: 40, color: AppColors.primary),
            const SizedBox(height: 10),
            Text('Press the new key',
                style: TextStyle(
                    color: C.text, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('A–Z, F1–F12 or "/"  ·  Esc = cancel',
                style: TextStyle(color: C.textMuted, fontSize: 11.5)),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
      ),
    );
  }
}
