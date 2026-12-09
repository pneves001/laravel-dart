part of 'container.dart';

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
