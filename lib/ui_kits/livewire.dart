/// Laravel Livewire + Flux UI server runtime & reactive HTML primitives
/// (powers Livewire Starter Kit, Breeze Livewire, and Jetstream Livewire).
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../illuminate/contracts/contracts.dart';
import '../illuminate/http/http.dart';
import '../illuminate/routing/routing.dart';
import '../illuminate/support/support.dart';
import '../illuminate/validation/validation.dart';

/// Exception thrown by Livewire snapshot or action verification failures.
class LivewireException extends HttpException {
  LivewireException(super.statusCode, super.message);
}

typedef LivewireAction = FutureOr<void> Function(List<dynamic> args);

/// Stateful server-rendered reactive component matching `Livewire\Component`.
abstract class LivewireComponent {
  String id = Str.random(20);
  Map<String, List<String>> errors = {};
  final List<Map<String, dynamic>> dispatches = [];
  String? redirectTo;

  /// Registered component name (e.g. `counter`, `settings.profile`).
  String get name;

  /// Property names that must not be mutated directly by client `wire:model` updates.
  Set<String> get lockedProperties => const {};

  /// Public reactive state serialized into signed Livewire snapshots.
  Map<String, dynamic> state();

  /// Restore component state from a verified snapshot or update payload.
  void hydrate(Map<String, dynamic> state);

  /// Declarative allowlist of invokable UI actions (`wire:click`, `wire:submit`).
  Map<String, LivewireAction> get actions => const {};

  /// Initial mount lifecycle hook.
  FutureOr<void> mount([Map<String, dynamic> params = const {}]) {}

  /// Apply a single client-side property update if not locked.
  void setProperty(String key, dynamic value) {
    if (lockedProperties.contains(key)) {
      throw LivewireException(403, 'Cannot update locked property [$key].');
    }
    final next = Map<String, dynamic>.from(state());
    next[key] = value;
    hydrate(next);
  }

  /// Validate current component state using Laravel validation rules.
  Future<Map<String, dynamic>> validate(
    Map<String, String> rules, {
    PresenceVerifier? presenceVerifier,
  }) async {
    final validator = Validator(
      state(),
      rules,
      presenceVerifier: presenceVerifier,
    );
    if (!await validator.passes()) {
      errors = validator.errors().getMessages();
      throw ValidationException(validator);
    }
    errors = {};
    return validator.validated();
  }

  void addError(String field, String message) {
    (errors[field] ??= []).add(message);
  }

  void resetValidation() {
    errors = {};
  }

  void dispatch(String event, [dynamic detail]) {
    dispatches.add({'event': event, 'params': detail});
  }

  void redirect(String url) {
    redirectTo = url;
  }

  /// Render HTML markup for this component.
  FutureOr<String> render();
}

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

/// Flux UI / Blade-compatible component helpers for Laravel's Livewire Starter Kit.
class FluxUi {
  FluxUi._();
  static const HtmlEscape _html = HtmlEscape(HtmlEscapeMode.element);
  static const HtmlEscape _attr = HtmlEscape(HtmlEscapeMode.attribute);

  static String heading(String text, {int level = 1}) {
    final tag = 'h${level.clamp(1, 6)}';
    final size = level == 1 ? 'text-2xl font-semibold' : 'text-lg font-medium';
    return '<$tag class="$size text-zinc-900 dark:text-zinc-100">${_html.convert(text)}</$tag>';
  }

  static String text(String content, {String? muted}) {
    final cls = muted == 'true'
        ? 'text-sm text-zinc-500 dark:text-zinc-400'
        : 'text-sm text-zinc-700 dark:text-zinc-200';
    return '<p class="$cls">${_html.convert(content)}</p>';
  }

  static String button(
    String label, {
    String variant = 'primary',
    String type = 'button',
    String? wireClick,
  }) {
    final cls = variant == 'danger'
        ? 'inline-flex items-center px-4 py-2 rounded-lg bg-red-600 text-white text-sm font-medium hover:bg-red-700'
        : variant == 'ghost'
            ? 'inline-flex items-center px-4 py-2 rounded-lg border border-zinc-300 dark:border-zinc-700 text-sm font-medium'
            : 'inline-flex items-center px-4 py-2 rounded-lg bg-zinc-900 dark:bg-white text-white dark:text-zinc-900 text-sm font-medium';
    final wire = wireClick != null ? ' wire:click="${_attr.convert(wireClick)}"' : '';
    return '<button type="${_attr.convert(type)}" class="$cls"$wire>${_html.convert(label)}</button>';
  }

  static String input({
    required String name,
    String label = '',
    String type = 'text',
    String value = '',
    String? wireModel,
    bool required = false,
    String? error,
  }) {
    final buf = StringBuffer('<div class="space-y-1.5">');
    if (label.isNotEmpty) {
      buf.write(
        '<label for="${_attr.convert(name)}" class="block text-sm font-medium text-zinc-700 dark:text-zinc-200">${_html.convert(label)}</label>',
      );
    }
    final wire = wireModel != null ? ' wire:model="${_attr.convert(wireModel)}"' : '';
    final req = required ? ' required' : '';
    buf.write(
      '<input id="${_attr.convert(name)}" name="${_attr.convert(name)}" type="${_attr.convert(type)}" value="${_attr.convert(value)}" class="w-full rounded-lg border border-zinc-300 dark:border-zinc-700 bg-white dark:bg-zinc-900 px-3 py-2 text-sm"$wire$req>',
    );
    if (error != null && error.isNotEmpty) {
      buf.write('<p class="text-xs text-red-600">${_html.convert(error)}</p>');
    }
    buf.write('</div>');
    return buf.toString();
  }

  static String card(String innerHtml, {String? title}) {
    final head = title != null && title.isNotEmpty
        ? '<div class="mb-4">${heading(title, level: 2)}</div>'
        : '';
    return '<div class="rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 p-6 shadow-sm">$head$innerHtml</div>';
  }

  static String badge(String label, {String color = 'zinc'}) {
    final bg = color == 'green'
        ? 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/40 dark:text-emerald-300'
        : color == 'red'
            ? 'bg-red-100 text-red-800 dark:bg-red-900/40 dark:text-red-300'
            : 'bg-zinc-100 text-zinc-800 dark:bg-zinc-800 dark:text-zinc-200';
    return '<span class="inline-flex items-center rounded-md px-2 py-0.5 text-xs font-medium $bg">${_html.convert(label)}</span>';
  }
}
