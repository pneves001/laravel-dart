part of 'contracts.dart';

/// Container contract (Illuminate\Contracts\Container\Container).
abstract class ContainerContract {
  bool bound(Object abstract);
  void bind(Object abstract, [Object? concrete, bool shared = false]);
  void singleton(Object abstract, [Object? concrete]);
  void scoped(Object abstract, [Object? concrete]);
  T instance<T>(Object abstract, T instance);
  void alias(Object abstract, String alias);
  T make<T>(Object abstract, [Map<String, dynamic> parameters = const {}]);
  bool has(Object id);
  void flush();
}
