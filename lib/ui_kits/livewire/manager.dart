import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../illuminate/http/http.dart';
import '../../illuminate/routing/routing.dart';
import '../../illuminate/support/support.dart';
import '../../illuminate/validation/validation.dart';
import 'component.dart';
import 'livewire_exception.dart';

/// Manages Livewire components, HMAC-SHA256 snapshot integrity, and `/livewire/update` lifecycle.
class LivewireManager {
  final Map<String, LivewireComponent Function()> _registry = {};
  String signingSecret;
  PresenceVerifier? presenceVerifier;

  LivewireManager({
    String? signingSecret,
    this.presenceVerifier,
  }) : signingSecret =
            (signingSecret != null && signingSecret.isNotEmpty)
                ? signingSecret
                : Str.random(64);

  void register(String name, LivewireComponent Function() factory) {
    _registry[name] = factory;
  }

  bool has(String name) => _registry.containsKey(name);

  LivewireComponent instantiate(String name) {
    final factory = _registry[name];
    if (factory == null) {
      throw LivewireException(404, 'Livewire component [$name] not found.');
    }
    return factory();
  }

  /// Mount a component on initial page render and wrap it in a signed Livewire root node.
  Future<String> mount(
    String name, [
    Map<String, dynamic> params = const {},
  ]) async {
    final comp = instantiate(name);
    await comp.mount(params);
    final snap = createSnapshot(comp);
    final html = await comp.render();
    return _wrapRootHtml(comp.id, snap, html);
  }

  /// Build an HMAC-SHA256 signed snapshot matching Livewire's tamper-proof memo protocol.
  Map<String, dynamic> createSnapshot(LivewireComponent comp) {
    final data = comp.state();
    final memo = <String, dynamic>{
      'id': comp.id,
      'name': comp.name,
      'errors': comp.errors,
    };
    final checksum = _computeChecksum(data, memo);
    return {
      'data': data,
      'memo': memo,
      'checksum': checksum,
    };
  }

  /// Verify snapshot HMAC checksum in constant time; throws [LivewireException] on tampering.
  void verifySnapshot(Map<String, dynamic> snapshot) {
    final data = (snapshot['data'] as Map<String, dynamic>?) ?? const {};
    final memo = (snapshot['memo'] as Map<String, dynamic>?) ?? const {};
    final provided = snapshot['checksum']?.toString() ?? '';
    final expected = _computeChecksum(data, memo);
    if (provided.isEmpty || !_constantTimeEquals(provided, expected)) {
      throw LivewireException(403, 'Corrupt or tampered Livewire snapshot checksum.');
    }
  }

  /// Process a single `/livewire/update` HTTP request payload.
  Future<Map<String, dynamic>> handleUpdate(Map<String, dynamic> payload) async {
    final componentsPayload = payload['components'];
    if (componentsPayload is! List) {
      throw LivewireException(400, 'Invalid Livewire payload.');
    }

    final results = <Map<String, dynamic>>[];

    for (final rawItem in componentsPayload) {
      final item = rawItem as Map<String, dynamic>;
      final rawSnap = item['snapshot'];
      final snapshot = rawSnap is String
          ? (jsonDecode(rawSnap) as Map<String, dynamic>)
          : Map<String, dynamic>.from(rawSnap as Map);

      verifySnapshot(snapshot);

      final memo = snapshot['memo'] as Map<String, dynamic>;
      final name = memo['name']?.toString() ?? '';
      final comp = instantiate(name);
      comp.id = memo['id']?.toString() ?? Str.random(20);
      comp.hydrate(Map<String, dynamic>.from(snapshot['data'] as Map));

      final updates = (item['updates'] as Map?)?.cast<String, dynamic>() ?? const {};
      for (final u in updates.entries) {
        comp.setProperty(u.key, u.value);
      }

      final calls = (item['calls'] as List?) ?? const [];
      for (final c in calls) {
        final callMap = (c as Map).cast<String, dynamic>();
        final method = callMap['method']?.toString() ?? '';
        final params = (callMap['params'] as List?) ?? const [];
        final handler = comp.actions[method];
        if (handler == null) {
          throw LivewireException(403, 'Livewire action [$method] is not allowed on [$name].');
        }
        try {
          await handler(params);
        } on ValidationException catch (ve) {
          comp.errors = ve.errors();
        }
      }

      final nextSnap = createSnapshot(comp);
      final innerHtml = await comp.render();
      final wrapped = _wrapRootHtml(comp.id, nextSnap, innerHtml);

      results.add({
        'snapshot': jsonEncode(nextSnap),
        'effects': {
          'html': wrapped,
          if (comp.dispatches.isNotEmpty) 'dispatches': comp.dispatches,
          if (comp.redirectTo != null) 'redirect': comp.redirectTo,
        },
      });
    }

    return {'components': results};
  }

  /// Register `/livewire/update` and `/livewire/livewire.js` endpoints.
  static void routes(Router router, LivewireManager livewire) {
    router.post('/livewire/update', (Request req) async {
      final body = req.body.isNotEmpty
          ? req.body
          : (jsonDecode(req.rawBody) as Map<String, dynamic>);
      final result = await livewire.handleUpdate(body);
      return JsonResponse(result);
    });

    router.get('/livewire/livewire.js', (Request req) {
      return Response(
        _minimalClientRuntimeJs,
        200,
        {'content-type': 'application/javascript; charset=utf-8'},
      );
    });
  }

  String _computeChecksum(Map<String, dynamic> data, Map<String, dynamic> memo) {
    final canonical = jsonEncode({'data': data, 'memo': memo});
    return Hmac(sha256, utf8.encode(signingSecret))
        .convert(utf8.encode(canonical))
        .toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static String _wrapRootHtml(
    String id,
    Map<String, dynamic> snapshot,
    String innerHtml,
  ) {
    const attrEsc = HtmlEscape(HtmlEscapeMode.attribute);
    final snapAttr = attrEsc.convert(jsonEncode(snapshot));
    return '<div wire:id="${attrEsc.convert(id)}" wire:snapshot="$snapAttr">$innerHtml</div>';
  }

  static const String _minimalClientRuntimeJs = r'''
(function () {
  async function sendUpdate(root, calls, updates) {
    const snap = root.getAttribute('wire:snapshot');
    const csrf = document.querySelector('meta[name="csrf-token"]')?.getAttribute('content') || '';
    const res = await fetch('/livewire/update', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-CSRF-TOKEN': csrf
      },
      body: JSON.stringify({ components: [{ snapshot: snap, updates: updates || {}, calls: calls || [] }] })
    });
    if (!res.ok) return;
    const payload = await res.json();
    const first = payload.components && payload.components[0];
    if (!first) return;
    if (first.effects && first.effects.redirect) {
      window.location.href = first.effects.redirect;
      return;
    }
    if (first.effects && first.effects.html) {
      const tpl = document.createElement('template');
      tpl.innerHTML = first.effects.html.trim();
      const next = tpl.content.firstElementChild;
      if (next) root.replaceWith(next);
    }
  }
  document.addEventListener('click', function (e) {
    const btn = e.target.closest('[wire\\:click]');
    if (!btn) return;
    const root = btn.closest('[wire\\:snapshot]');
    if (!root) return;
    const method = btn.getAttribute('wire:click');
    const updates = {};
    root.querySelectorAll('[wire\\:model]').forEach(function (el) {
      updates[el.getAttribute('wire:model')] = el.type === 'checkbox' ? el.checked : el.value;
    });
    sendUpdate(root, [{ method: method, params: [] }], updates);
  });
})();
''';
}
