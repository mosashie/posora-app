// lib/src/views/lan/lan_connect_form.dart
//
// "Connect this PC to the shop's main PC". Used from the setup wizard, from
// Settings and from the "cannot reach the main PC" screen, so it only uses
// plain Material widgets (no app controllers) and works before the app has
// started.

import 'dart:io';

import 'package:flutter/material.dart';

import 'package:posora/lan/lan_config.dart';
import 'package:posora/lan/lan_discovery.dart';
import 'package:posora/lan/remote_database.dart';

class LanConnectForm extends StatefulWidget {
  const LanConnectForm({super.key});

  @override
  State<LanConnectForm> createState() => _LanConnectFormState();
}

class _LanConnectFormState extends State<LanConnectForm> {
  final _address = TextEditingController();
  final _port = TextEditingController(text: '${LanConfig.defaultPort}');
  final _code = TextEditingController();
  final _name = TextEditingController(text: _defaultName());

  bool _searching = false;
  bool _busy = false;
  bool _done = false;
  String? _error;
  List<FoundMainPc> _found = const [];

  static String _defaultName() {
    try {
      return Platform.localHostname;
    } catch (_) {
      return 'Counter PC';
    }
  }

  @override
  void dispose() {
    _address.dispose();
    _port.dispose();
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _searching = true;
      _error = null;
    });
    final list = await findMainPcs();
    if (!mounted) return;
    setState(() {
      _searching = false;
      _found = list;
      if (list.length == 1) {
        _address.text = list.first.address;
        _port.text = '${list.first.port}';
      }
      if (list.isEmpty) {
        _error =
            'No main PC found automatically. Type its address (shown in Settings → Multi-PC on the main PC).';
      }
    });
  }

  Future<void> _connect() async {
    final host = _address.text.trim();
    final port = int.tryParse(_port.text.trim()) ?? LanConfig.defaultPort;
    final code = _code.text.trim();
    if (host.isEmpty) {
      setState(() => _error = 'Enter the main PC address, or press Find.');
      return;
    }
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit pairing code from the main PC.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await LanClient.info(host, port);
      final name = _name.text.trim().isEmpty ? 'Counter PC' : _name.text.trim();
      final token = await LanClient.pair(host, port, code, name);
      await LanConfig.instance.becomeClient(
          address: host, port: port, token: token, deviceName: name);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _doneView(context);
    final t = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
            'On the main PC open Posora → Settings → Multi-PC. It shows the address and a 6-digit pairing code.',
            style: t.textTheme.bodySmall),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: _address,
              decoration: const InputDecoration(
                  labelText: 'Main PC address', hintText: '192.168.1.10',
                  isDense: true, border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _port,
              decoration: const InputDecoration(
                  labelText: 'Port', isDense: true, border: OutlineInputBorder()),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _searching ? null : _search,
            icon: _searching
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.search_rounded, size: 18),
            label: Text(_searching ? 'Searching…' : 'Find the main PC'),
          ),
        ),
        if (_found.length > 1)
          Wrap(spacing: 8, children: [
            for (final f in _found)
              ActionChip(
                label: Text('${f.name} (${f.address})'),
                onPressed: () => setState(() {
                  _address.text = f.address;
                  _port.text = '${f.port}';
                }),
              ),
          ]),
        const SizedBox(height: 8),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(
              labelText: 'Pairing code (6 digits)',
              counterText: '',
              isDense: true,
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          decoration: const InputDecoration(
              labelText: 'Name of this PC',
              hintText: 'Counter 2',
              isDense: true,
              border: OutlineInputBorder()),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: t.colorScheme.error)),
        ],
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _connect,
            child: Text(_busy ? 'Connecting…' : 'Connect'),
          ),
        ),
      ],
    );
  }

  Widget _doneView(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_rounded, color: Colors.green, size: 36),
          const SizedBox(height: 10),
          Text('Connected to the main PC',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text(
              'Posora must now restart to use the main PC\'s data. Close it, then open it again.'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => exit(0),
              child: const Text('Close Posora'),
            ),
          ),
        ],
      );
}

/// Convenience: show the form in a dialog.
Future<void> showLanConnectDialog(BuildContext context) => showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Connect to the main PC',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  const LanConnectForm(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
