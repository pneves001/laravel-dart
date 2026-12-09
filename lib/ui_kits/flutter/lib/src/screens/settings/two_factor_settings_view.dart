import 'package:flutter/material.dart';

import '../../laravel_client.dart';
import '../../models/two_factor.dart';

/// Two-Factor TOTP setup, confirmation, and recovery codes view.
class LaravelTwoFactorSettingsView extends StatefulWidget {
  final LaravelClient client;
  const LaravelTwoFactorSettingsView({super.key, required this.client});

  @override
  State<LaravelTwoFactorSettingsView> createState() =>
      _LaravelTwoFactorSettingsViewState();
}

class _LaravelTwoFactorSettingsViewState
    extends State<LaravelTwoFactorSettingsView> {
  bool _enabled = false;
  TwoFactorSetup? _setup;
  final _codeCtrl = TextEditingController();
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final st = await widget.client.twoFactorStatus();
      if (mounted) {
        setState(() => _enabled = st['two_factor_enabled'] == true);
      }
    } catch (_) {}
  }

  Future<void> _enable() async {
    final setup = await widget.client.enableTwoFactor();
    if (mounted) setState(() => _setup = setup);
  }

  Future<void> _confirm() async {
    try {
      await widget.client.confirmTwoFactor(_codeCtrl.text.trim());
      if (mounted) {
        setState(() {
          _enabled = true;
          _message = 'Two-factor authentication confirmed.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    }
  }

  Future<void> _disable() async {
    await widget.client.disableTwoFactor();
    if (mounted) {
      setState(() {
        _enabled = false;
        _setup = null;
        _message = 'Two-factor authentication disabled.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Two-Factor Authentication', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_message != null) ...[
                  Text(_message!),
                  const SizedBox(height: 8),
                ],
                if (!_enabled && _setup == null)
                  FilledButton(
                    onPressed: _enable,
                    child: const Text('Enable Two-Factor Authentication'),
                  ),
                if (_setup != null && !_enabled) ...[
                  SelectableText('Secret key: ${_setup!.secret}'),
                  const SizedBox(height: 8),
                  SelectableText('OTPAuth URL: ${_setup!.otpauthUrl}'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _codeCtrl,
                    decoration: const InputDecoration(labelText: 'Confirm 6-digit TOTP code'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _confirm, child: const Text('Confirm')),
                ],
                if (_enabled)
                  OutlinedButton(
                    onPressed: _disable,
                    child: const Text('Disable Two-Factor Authentication'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
