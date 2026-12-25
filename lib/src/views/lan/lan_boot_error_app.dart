// lib/src/views/lan/lan_boot_error_app.dart
//
// Shown instead of Posora when this PC is set up as an extra PC but cannot
// reach the main PC at start-up (main PC off, wifi down, address changed).

import 'package:flutter/material.dart';

import 'package:posora/lan/lan_config.dart';
import 'package:posora/src/views/lan/lan_connect_form.dart';

class LanBootErrorApp extends StatefulWidget {
  final String error;
  final Future<void> Function() onRetry;
  const LanBootErrorApp({super.key, required this.error, required this.onRetry});

  @override
  State<LanBootErrorApp> createState() => _LanBootErrorAppState();
}

class _LanBootErrorAppState extends State<LanBootErrorApp> {
  bool _busy = false;

  Future<void> _retry() async {
    setState(() => _busy = true);
    await widget.onRetry(); // replaces this app when it works
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _standalone(BuildContext ctx) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Use this PC alone?'),
        content: const Text(
            'This PC will start its own empty database. The shop\'s data stays on the main PC and is not copied here.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Use alone')),
        ],
      ),
    );
    if (ok == true) {
      await LanConfig.instance.becomeStandalone();
      await _retry();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.wifi_off_rounded,
                        size: 42, color: Colors.orangeAccent),
                    const SizedBox(height: 14),
                    Text('Cannot reach the main PC',
                        style: Theme.of(ctx).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                        'Make sure the main PC is switched on, Posora is open there, and both PCs are on the same network.',
                        style: Theme.of(ctx).textTheme.bodyMedium),
                    const SizedBox(height: 10),
                    Text(widget.error,
                        style: Theme.of(ctx)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: Colors.white54)),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _retry,
                        child: Text(_busy ? 'Trying…' : 'Try again'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => showLanConnectDialog(ctx),
                        child: const Text('Connect to a different main PC'),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _standalone(ctx),
                      child: const Text('Use this PC alone'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
