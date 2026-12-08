import '../../laravel_dart.dart';

/// Port of `App\Models\User`.
class User extends Model with Notifiable implements Authenticatable {
  User([super.initialAttributes]);

  @override
  String get table => 'users';

  @override
  List<String> get fillable => const ['name', 'email', 'password'];

  @override
  List<String> get hidden => const ['password', 'remember_token'];

  @override
  Map<String, String> get casts => const {
        'email_verified_at': 'datetime',
        'password': 'hashed',
      };

  @override
  void setAttribute(String key, dynamic val) {
    if (key == 'password' &&
        val is String &&
        !val.startsWith(r'$pbkdf2-sha256$')) {
      super.setAttribute(key, Hash.make(val));
      return;
    }
    super.setAttribute(key, val);
  }

  String? get name => getAttribute('name')?.toString();
  String? get email => getAttribute('email')?.toString();

  @override
  String getAuthIdentifierName() => primaryKey;

  @override
  dynamic getAuthIdentifier() => attributes[primaryKey];

  @override
  String getAuthPasswordName() => 'password';

  @override
  String? getAuthPassword() => attributes['password']?.toString();

  @override
  String? getRememberToken() => attributes[getRememberTokenName()]?.toString();

  @override
  void setRememberToken(String? value) {
    attributes[getRememberTokenName()] = value;
  }

  @override
  String getRememberTokenName() => 'remember_token';

  static EloquentBuilder<User> query([DatabaseConnection? conn]) =>
      EloquentBuilder<User>(User.new, conn);
}
