part of 'auth.dart';

/// Generic Authenticatable user record for DatabaseUserProvider.
class GenericUser implements Authenticatable, Arrayable {
  final Map<String, dynamic> attributes;

  GenericUser(Map<String, dynamic> attrs)
      : attributes = Map<String, dynamic>.from(attrs);

  @override
  String getAuthIdentifierName() => 'id';

  @override
  dynamic getAuthIdentifier() => attributes[getAuthIdentifierName()];

  @override
  String getAuthPasswordName() => 'password';

  @override
  String? getAuthPassword() => attributes[getAuthPasswordName()]?.toString();

  @override
  String? getRememberToken() => attributes[getRememberTokenName()]?.toString();

  @override
  void setRememberToken(String? value) {
    attributes[getRememberTokenName()] = value;
  }

  @override
  String getRememberTokenName() => 'remember_token';

  dynamic operator [](String key) => attributes[key];

  @override
  Map<String, dynamic> toArray() => Map<String, dynamic>.from(attributes);
}
