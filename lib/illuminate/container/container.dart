/// Illuminate\Container ported to Dart.
library;

import '../contracts/contracts.dart';

typedef BindingFactory = dynamic Function(Container container, Map<String, dynamic> parameters);

class _Binding {
  final Object concrete;
  final bool shared;
  final bool scoped;

  const _Binding({
    required this.concrete,
    required this.shared,
    this.scoped = false,
  });
}

/// Contextual binding builder (`container.when(Consumer).needs(Contract).give(Impl)`).
class ContextualBindingBuilder {
  final Container _container;
  final List<Object> _concretes;
  Object? _needs;

  ContextualBindingBuilder(this._container, this._concretes);

  ContextualBindingBuilder needs(Object abstract) {
    _needs = abstract;
    return this;
  }

  void give(Object implementation) {
    if (_needs == null) {
      throw StateError('Contextual binding needs() must be called before give().');
    }
    for (final concrete in _concretes) {
      _container.addContextualBinding(concrete, _needs!, implementation);
    }
  }
}

/// Laravel IoC Service Container ported to Dart.
class Container implements ContainerContract {
  final Map<Object, _Binding> _bindings = {};
  final Map<Object, dynamic> _instances = {};
  final Set<Object> _scopedInstances = {};
  final Map<String, Object> _aliases = {};
  final Map<Object, Map<Object, Object>> _contextual = {};
  final Map<Object, List<void Function(dynamic, Container)>> _resolvingCallbacks = {};
  final List<void Function(dynamic, Container)> _globalResolvingCallbacks = [];
  final List<Object> _buildStack = [];

  static Container? _instance;

  static Container getInstance() => _instance ??= Container();

  static void setInstance(Container? container) {
    _instance = container;
  }

  @override
  bool bound(Object abstract) {
    final key = getAlias(abstract);
    return _bindings.containsKey(key) ||
        _instances.containsKey(key) ||
        _aliases.containsKey(_keyName(abstract));
  }

  @override
  bool has(Object id) => bound(id);

  @override
  void bind(Object abstract, [Object? concrete, bool shared = false]) {
    _dropStaleInstances(abstract);
    final resolvedConcrete = concrete ?? abstract;
    _bindings[abstract] = _Binding(concrete: resolvedConcrete, shared: shared);
  }

  void bindIf(Object abstract, [Object? concrete, bool shared = false]) {
    if (!bound(abstract)) {
      bind(abstract, concrete, shared);
    }
  }

  @override
  void singleton(Object abstract, [Object? concrete]) {
    bind(abstract, concrete, true);
  }

  void singletonIf(Object abstract, [Object? concrete]) {
    if (!bound(abstract)) {
      singleton(abstract, concrete);
    }
  }

  @override
  void scoped(Object abstract, [Object? concrete]) {
    _dropStaleInstances(abstract);
    final resolvedConcrete = concrete ?? abstract;
    _bindings[abstract] = _Binding(
      concrete: resolvedConcrete,
      shared: true,
      scoped: true,
    );
    _scopedInstances.add(abstract);
  }

  @override
  T instance<T>(Object abstract, T instance) {
    _removeAbstractAlias(abstract);
    _aliases.remove(_keyName(abstract));
    _instances[abstract] = instance;
    return instance;
  }

  @override
  void alias(Object abstract, String alias) {
    if (alias == abstract) {
      throw ArgumentError('[$alias] is aliased to itself.');
    }
    _aliases[alias] = abstract;
  }

  Object getAlias(Object abstract) {
    if (abstract is String && _aliases.containsKey(abstract)) {
      return getAlias(_aliases[abstract]!);
    }
    return abstract;
  }

  ContextualBindingBuilder when(Object concrete) {
    final concretes = concrete is List ? concrete.cast<Object>() : <Object>[concrete];
    return ContextualBindingBuilder(this, concretes);
  }

  void addContextualBinding(Object concrete, Object abstract, Object implementation) {
    _contextual.putIfAbsent(concrete, () => {})[abstract] = implementation;
  }

  @override
  T make<T>(Object abstract, [Map<String, dynamic> parameters = const {}]) {
    return _resolve(abstract, parameters) as T;
  }

  T makeWith<T>(Object abstract, Map<String, dynamic> parameters) =>
      make<T>(abstract, parameters);

  dynamic _resolve(Object abstract, Map<String, dynamic> parameters) {
    final resolvedAbstract = getAlias(abstract);
    final contextualConcrete = _getContextualConcrete(resolvedAbstract);

    final needsContextualBuild =
        parameters.isNotEmpty || contextualConcrete != null;

    if (_instances.containsKey(resolvedAbstract) && !needsContextualBuild) {
      return _instances[resolvedAbstract];
    }

    final binding = _bindings[resolvedAbstract];
    final concrete = contextualConcrete ?? binding?.concrete ?? resolvedAbstract;

    if (_buildStack.contains(resolvedAbstract)) {
      throw BindingResolutionException(
        'Circular dependency detected while resolving [$resolvedAbstract].',
      );
    }

    _buildStack.add(resolvedAbstract);
    try {
      final object = _build(concrete, parameters);

      if ((binding?.shared ?? false) && !needsContextualBuild) {
        _instances[resolvedAbstract] = object;
        if (binding?.scoped ?? false) {
          _scopedInstances.add(resolvedAbstract);
        }
      }

      _fireResolvingCallbacks(resolvedAbstract, object);
      return object;
    } finally {
      _buildStack.removeLast();
    }
  }

  Object? _getContextualConcrete(Object abstract) {
    if (_buildStack.isEmpty) return null;
    final parent = _buildStack.last;
    return _contextual[parent]?[abstract];
  }

  dynamic _build(Object concrete, Map<String, dynamic> parameters) {
    if (concrete is BindingFactory) {
      return concrete(this, parameters);
    }
    if (concrete is Function) {
      return Function.apply(concrete, const []);
    }
    if (concrete is Type) {
      throw BindingResolutionException(
        'Target [$concrete] is not instantiable without a factory binding in Dart.',
      );
    }
    if (concrete is String) {
      throw BindingResolutionException(
        'Target [$concrete] does not have a registered binding.',
      );
    }
    return concrete;
  }

  /// Invoke a callback with optional parameters.
  dynamic call(Function callback, [List<dynamic> positional = const []]) {
    return Function.apply(callback, positional);
  }

  void resolving(Object abstractOrCallback, [void Function(dynamic, Container)? callback]) {
    if (abstractOrCallback is void Function(dynamic, Container) && callback == null) {
      _globalResolvingCallbacks.add(abstractOrCallback);
      return;
    }
    if (callback != null) {
      _resolvingCallbacks.putIfAbsent(abstractOrCallback, () => []).add(callback);
    }
  }

  void _fireResolvingCallbacks(Object abstract, dynamic object) {
    for (final cb in _globalResolvingCallbacks) {
      cb(object, this);
    }
    final list = _resolvingCallbacks[abstract];
    if (list != null) {
      for (final cb in list) {
        cb(object, this);
      }
    }
  }

  void forgetScopedInstances() {
    for (final key in _scopedInstances) {
      _instances.remove(key);
    }
  }

  void forgetInstance(Object abstract) {
    _instances.remove(abstract);
  }

  void _dropStaleInstances(Object abstract) {
    _instances.remove(abstract);
    _aliases.remove(_keyName(abstract));
  }

  void _removeAbstractAlias(Object searched) {
    final keysToRemove = <String>[];
    _aliases.forEach((alias, abstract) {
      if (abstract == searched) keysToRemove.add(alias);
    });
    for (final k in keysToRemove) {
      _aliases.remove(k);
    }
  }

  String _keyName(Object key) => key.toString();

  @override
  void flush() {
    _aliases.clear();
    _bindings.clear();
    _instances.clear();
    _scopedInstances.clear();
    _contextual.clear();
    _resolvingCallbacks.clear();
    _globalResolvingCallbacks.clear();
  }
}
