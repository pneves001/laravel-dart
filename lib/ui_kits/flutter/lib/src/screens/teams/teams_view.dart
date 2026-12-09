import 'package:flutter/material.dart';

import '../../auth_controller.dart';

/// Jetstream Teams management & switcher view.
class LaravelTeamsView extends StatefulWidget {
  final LaravelAuthController auth;
  const LaravelTeamsView({super.key, required this.auth});

  @override
  State<LaravelTeamsView> createState() => _LaravelTeamsViewState();
}

class _LaravelTeamsViewState extends State<LaravelTeamsView> {
  final _teamCtrl = TextEditingController();

  @override
  void dispose() {
    _teamCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _teamCtrl.text.trim();
    if (name.isEmpty) return;
    final ok = await widget.auth.createTeam(name);
    if (ok) _teamCtrl.clear();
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
                Text('Teams', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _teamCtrl,
                        decoration: const InputDecoration(labelText: 'New team name'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(onPressed: _create, child: const Text('Create team')),
                  ],
                ),
                const SizedBox(height: 16),
                for (final t in widget.auth.teams)
                  ListTile(
                    title: Text(t.name),
                    subtitle: Text(t.personalTeam ? 'Personal team' : 'Team'),
                    trailing: widget.auth.user?.currentTeamId == t.id
                        ? const Chip(label: Text('Current'))
                        : OutlinedButton(
                            onPressed: () => widget.auth.switchTeam(t.id),
                            child: const Text('Switch'),
                          ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
