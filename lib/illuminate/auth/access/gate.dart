part of '../auth.dart';

typedef GateAbility = FutureOr<dynamic> Function(
    Authenticatable? user, List<dynamic> arguments);

/// Authorization Gate (`Illuminate\Auth\Access\Gate`).
class Gate {
  final Authenticatable? Function() userResolver;
  final Map<String, GateAbility> _abilities = {};
  final List<FutureOr<bool?> Function(Authenticatable?, String, List<dynamic>)> _before = [];

  Gate(this.userResolver);

  void define(String ability, GateAbility callback) => _abilities[ability] = callback;

  void before(
      FutureOr<bool?> Function(Authenticatable? user, String ability, List<dynamic> args)
          callback) {
    _before.add(callback);
  }

  bool has(String ability) => _abilities.containsKey(ability);

  Future<bool> allows(String ability, [List<dynamic> arguments = const []]) async {
    final resp = await inspect(ability, arguments);
    return resp.allowed;
  }

  Future<bool> denies(String ability, [List<dynamic> arguments = const []]) async =>
      !(await allows(ability, arguments));

  Future<AccessResponse> inspect(String ability, [List<dynamic> arguments = const []]) async {
    final user = userResolver();
    for (final cb in _before) {
      final res = await cb(user, ability, arguments);
      if (res == true) return AccessResponse.allow();
      if (res == false) return AccessResponse.deny();
    }

    final fn = _abilities[ability];
    if (fn == null) return AccessResponse.deny();
    final result = await fn(user, arguments);
    if (result is AccessResponse) return result;
    return result == true ? AccessResponse.allow() : AccessResponse.deny();
  }

  Future<AccessResponse> authorize(String ability,
      [List<dynamic> arguments = const []]) async {
    final resp = await inspect(ability, arguments);
    resp.authorize();
    return resp;
  }

  Gate forUser(Authenticatable? user) => Gate(() => user)
    .._abilities.addAll(_abilities)
    .._before.addAll(_before);
}
