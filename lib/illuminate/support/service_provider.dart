part of 'support.dart';

/// Base class for Laravel Service Providers (`Illuminate\Support\ServiceProvider`).
abstract class ServiceProvider {
  late dynamic app;

  void setApplication(dynamic application) {
    app = application;
  }

  /// Register bindings in the container.
  FutureOr<void> register() {}

  /// Bootstrap application services after all providers are registered.
  FutureOr<void> boot() {}
}
