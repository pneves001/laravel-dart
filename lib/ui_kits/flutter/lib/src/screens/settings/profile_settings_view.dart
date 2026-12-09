import 'package:flutter/material.dart';

import '../../auth_controller.dart';

/// Profile settings panel (`/api/settings/profile`).
class LaravelProfileSettingsView extends StatefulWidget {
  final LaravelAuthController auth;
  const LaravelProfileSettingsView({super.key, required this.auth});

  @override
  State<LaravelProfileSettingsView> createState() =>
      _LaravelProfileSettingsViewState();
}

class _LaravelProfileSettingsViewState extends State<LaravelProfileSettingsView> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  String? _savedBanner;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.auth.user?.name ?? '');
    _emailCtrl = TextEditingController(text: widget.auth.user?.email ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final ok = await widget.auth.updateProfile(
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
    );
    if (ok && mounted) {
      setState(() => _savedBanner = 'Saved.');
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
                Text('Profile information', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Name',
                    errorText: widget.auth.fieldError('name'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _emailCtrl,
                  decoration: InputDecoration(
                    labelText: 'Email address',
                    errorText: widget.auth.fieldError('email'),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    FilledButton(onPressed: _save, child: const Text('Save')),
                    if (_savedBanner != null) ...[
                      const SizedBox(width: 12),
                      Text(_savedBanner!),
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
