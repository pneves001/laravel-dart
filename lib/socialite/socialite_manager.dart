part of 'socialite.dart';

/// Socialite Manager (`Laravel\Socialite\SocialiteManager`).
class SocialiteManager {
  final Map<String, AbstractSocialiteProvider Function()> _builders = {};

  void registerDriver(
      String name, AbstractSocialiteProvider Function() builder) {
    _builders[name] = builder;
  }

  AbstractSocialiteProvider driver(String name) {
    final builder = _builders[name];
    if (builder == null) {
      throw StateError('Socialite driver [$name] is not configured.');
    }
    return builder();
  }
}
