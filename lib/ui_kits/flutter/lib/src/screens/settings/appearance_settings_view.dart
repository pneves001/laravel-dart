import 'package:flutter/material.dart';

import '../../auth_controller.dart';

/// Appearance Light / Dark / System switcher (`/api/settings/appearance`).
class LaravelAppearanceSettingsView extends StatelessWidget {
  final LaravelAuthController auth;
  const LaravelAppearanceSettingsView({super.key, required this.auth});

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
                Text('Appearance settings', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text("Update your account's appearance theme preference."),
                const SizedBox(height: 16),
                SegmentedButton<String>(
                  key: const ValueKey('appearance_selector'),
                  segments: const [
                    ButtonSegment(value: 'light', label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                    ButtonSegment(value: 'dark', label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
                    ButtonSegment(value: 'system', label: Text('System'), icon: Icon(Icons.desktop_windows_outlined)),
                  ],
                  selected: {auth.themeMode.name},
                  onSelectionChanged: (sel) => auth.updateAppearance(sel.first),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
