import 'package:flutter/material.dart';

import '../auth_controller.dart';
import '../client.dart';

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
            builder: (_) => _DashboardOverview(auth: widget.auth),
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

class _DashboardOverview extends StatelessWidget {
  final LaravelAuthController auth;
  const _DashboardOverview({required this.auth});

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

/// Password update panel (`/api/settings/password`).
class LaravelPasswordSettingsView extends StatefulWidget {
  final LaravelAuthController auth;
  const LaravelPasswordSettingsView({super.key, required this.auth});

  @override
  State<LaravelPasswordSettingsView> createState() =>
      _LaravelPasswordSettingsViewState();
}

class _LaravelPasswordSettingsViewState extends State<LaravelPasswordSettingsView> {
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

/// Two-Factor TOTP setup, confirmation, and recovery codes view.
class LaravelTwoFactorSettingsView extends StatefulWidget {
  final LaravelClient client;
  const LaravelTwoFactorSettingsView({super.key, required this.client});

  @override
  State<LaravelTwoFactorSettingsView> createState() =>
      _LaravelTwoFactorSettingsViewState();
}

class _LaravelTwoFactorSettingsViewState extends State<LaravelTwoFactorSettingsView> {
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

/// Sanctum/Jetstream Personal API Tokens management view.
class LaravelApiTokensView extends StatefulWidget {
  final LaravelClient client;
  const LaravelApiTokensView({super.key, required this.client});

  @override
  State<LaravelApiTokensView> createState() => _LaravelApiTokensViewState();
}

class _LaravelApiTokensViewState extends State<LaravelApiTokensView> {
  final _nameCtrl = TextEditingController();
  List<LaravelApiToken> _tokens = const [];
  String? _newPlainToken;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final list = await widget.client.listApiTokens();
      if (mounted) setState(() => _tokens = list);
    } catch (_) {}
  }

  Future<void> _create() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final created = await widget.client.createApiToken(name: name);
    _nameCtrl.clear();
    if (mounted) setState(() => _newPlainToken = created.plainTextToken);
    await _refresh();
  }

  Future<void> _revoke(int id) async {
    await widget.client.revokeApiToken(id);
    await _refresh();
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
                Text('API Tokens', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                if (_newPlainToken != null) ...[
                  SelectableText('New token (copy now): $_newPlainToken'),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(labelText: 'Token name'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(onPressed: _create, child: const Text('Create')),
                  ],
                ),
                const SizedBox(height: 16),
                for (final t in _tokens)
                  ListTile(
                    title: Text(t.name),
                    subtitle: Text('Abilities: ${t.abilities.join(', ')}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _revoke(t.id),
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
