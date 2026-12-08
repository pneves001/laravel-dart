import '../../app/models/user.dart';
import '../../laravel_dart.dart';

/// Port of `Database\Factories\UserFactory`.
class UserFactory extends ModelFactory<User> {
  final Faker _faker = Faker();
  static String? _passwordHash;

  UserFactory([super.connection]);

  @override
  Map<String, dynamic> definition() {
    _passwordHash ??= Hash.make('password');
    return {
      'name': _faker.name(),
      'email': _faker.safeEmail(),
      'email_verified_at': DateTime.now().toIso8601String(),
      'password': _passwordHash,
      'remember_token': Str.random(10),
    };
  }

  UserFactory unverified() => this;

  @override
  User makeInstance(Map<String, dynamic> attributes) {
    final user = User();
    user.forceFill(attributes);
    return user;
  }
}
