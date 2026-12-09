import 'dart:async';

import '../../illuminate/support/support.dart';
import '../../illuminate/validation/validation.dart';
import 'livewire_exception.dart';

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
