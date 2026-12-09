import 'package:flutter/material.dart';

import '../../auth_controller.dart';

/// Password update panel (`/api/settings/password`).
class LaravelPasswordSettingsView extends StatefulWidget {
  final LaravelAuthController auth;
  const LaravelPasswordSettingsView({super.key, required this.auth});

  @override
  State<LaravelPasswordSettingsView> createState() =>
      _LaravelPasswordSettingsViewState();
}

class _LaravelPasswordSettingsViewState
    extends State<LaravelPasswordSettingsView> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _status;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final ok = await widget.auth.updatePassword(
      currentPassword: _currentCtrl.text,
      password: _newCtrl.text,
      passwordConfirmation: _confirmCtrl.text,
    );
    if (ok && mounted) {
      _currentCtrl.clear();
      _newCtrl.clear();
      _confirmCtrl.clear();
      setState(() => _status = 'Password updated.');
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
                Text('Update password', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                TextField(
                  controller: _currentCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Current password',
                    errorText: widget.auth.fieldError('current_password'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _newCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'New password',
                    errorText: widget.auth.fieldError('password'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirm password'),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    FilledButton(onPressed: _save, child: const Text('Update password')),
                    if (_status != null) ...[
                      const SizedBox(width: 12),
                      Text(_status!),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
