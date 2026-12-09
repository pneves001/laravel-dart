import 'package:flutter/material.dart';

import '../../auth_controller.dart';
import '../settings/appearance_settings_view.dart';
import '../settings/password_settings_view.dart';
import '../settings/profile_settings_view.dart';
import '../settings/two_factor_settings_view.dart';
import '../teams/teams_view.dart';
import '../tokens/api_tokens_view.dart';
import 'overview_view.dart';

/// Custom navigation destination supplied by an end-to-end Flutter application.
class LaravelNavPage {
  final String label;
  final IconData icon;
  final WidgetBuilder builder;

  const LaravelNavPage({
    required this.label,
    required this.icon,
    required this.builder,
  });
}

/// Complete Starter Kit Dashboard + Settings Shell with navigation, team switcher, and appearance mode.
class LaravelDashboardShell extends StatefulWidget {
  final LaravelAuthController auth;
  final String title;
  final List<LaravelNavPage> extraPages;

  const LaravelDashboardShell({
    super.key,
    required this.auth,
    this.title = 'Laravel Dart',
    this.extraPages = const [],
  });

  @override
  State<LaravelDashboardShell> createState() => _LaravelDashboardShellState();
}

class _LaravelDashboardShellState extends State<LaravelDashboardShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.auth,
      builder: (context, _) {
        final destinations = <_NavEntry>[
          _NavEntry(
            label: 'Dashboard',
            icon: Icons.dashboard_outlined,
            builder: (_) => DashboardOverview(auth: widget.auth),
          ),
          for (final extra in widget.extraPages)
            _NavEntry(
              label: extra.label,
              icon: extra.icon,
              builder: extra.builder,
            ),
          _NavEntry(
            label: 'Profile',
            icon: Icons.person_outline,
            builder: (_) => LaravelProfileSettingsView(auth: widget.auth),
          ),
          _NavEntry(
            label: 'Password',
            icon: Icons.lock_outline,
            builder: (_) => LaravelPasswordSettingsView(auth: widget.auth),
          ),
          _NavEntry(
            label: 'Two-Factor',
            icon: Icons.verified_user_outlined,
            builder: (_) => LaravelTwoFactorSettingsView(client: widget.auth.client),
          ),
          _NavEntry(
            label: 'Appearance',
            icon: Icons.palette_outlined,
            builder: (_) => LaravelAppearanceSettingsView(auth: widget.auth),
          ),
          _NavEntry(
            label: 'Teams',
            icon: Icons.groups_outlined,
            builder: (_) => LaravelTeamsView(auth: widget.auth),
          ),
          _NavEntry(
            label: 'API Tokens',
            icon: Icons.key_outlined,
            builder: (_) => LaravelApiTokensView(client: widget.auth.client),
          ),
        ];

        final idx = _selectedIndex.clamp(0, destinations.length - 1);
        final wide = MediaQuery.sizeOf(context).width >= 840;

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.title),
            actions: [
              if (widget.auth.user != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(child: Text(widget.auth.user!.name)),
                ),
              IconButton(
                key: const ValueKey('logout_button'),
                tooltip: 'Log out',
                icon: const Icon(Icons.logout),
                onPressed: widget.auth.isBusy ? null : widget.auth.logout,
              ),
            ],
          ),
          drawer: wide
              ? null
              : Drawer(
                  child: SafeArea(
                    child: ListView.builder(
                      itemCount: destinations.length,
                      itemBuilder: (context, i) {
                        final item = destinations[i];
                        return ListTile(
                          leading: Icon(item.icon),
                          title: Text(item.label),
                          selected: i == idx,
                          onTap: () {
                            setState(() => _selectedIndex = i);
                            Navigator.of(context).pop();
                          },
                        );
                      },
                    ),
                  ),
                ),
          body: Row(
            children: [
              if (wide)
                NavigationRail(
                  selectedIndex: idx,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (i) => setState(() => _selectedIndex = i),
                  destinations: [
                    for (final d in destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        label: Text(d.label),
                      ),
                  ],
                ),
              if (wide) const VerticalDivider(width: 1),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: destinations[idx].builder(context),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NavEntry {
  final String label;
  final IconData icon;
  final WidgetBuilder builder;
  const _NavEntry({
    required this.label,
    required this.icon,
    required this.builder,
  });
}
