import 'package:flutter/material.dart';

import '../../auth_controller.dart';

/// Default overview panel rendered inside [LaravelDashboardShell].
class DashboardOverview extends StatelessWidget {
  final LaravelAuthController auth;

  const DashboardOverview({super.key, required this.auth});

  @override
  Widget build(BuildContext context) {
    final user = auth.user;
    return ListView(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back, ${user?.name ?? 'User'}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text('Signed in as ${user?.email ?? ''}'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    Chip(label: Text('Theme: ${auth.themeMode.name}')),
                    Chip(label: Text('Teams: ${auth.teams.length}')),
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
