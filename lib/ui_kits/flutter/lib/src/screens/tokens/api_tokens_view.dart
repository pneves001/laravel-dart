import 'package:flutter/material.dart';

import '../../laravel_client.dart';
import '../../models/api_token.dart';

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
