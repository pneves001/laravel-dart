part of 'auth.dart';

/// Database-backed UserProvider (`Illuminate\Auth\DatabaseUserProvider`).
class DatabaseUserProvider implements UserProvider {
  final DatabaseConnection connection;
  final HasherContract hasher;
  final String table;
  final Authenticatable Function(Map<String, dynamic> row)? modelFactory;

  DatabaseUserProvider(
    this.connection,
    this.hasher, {
    this.table = 'users',
    this.modelFactory,
  });

  Authenticatable _hydrate(Map<String, dynamic> row) =>
      modelFactory != null ? modelFactory!(row) : GenericUser(row);

  @override
  Future<Authenticatable?> retrieveById(dynamic identifier) async {
    final row =
        await connection.table(table).where('id', identifier).firstAsync();
    return row == null ? null : _hydrate(row);
  }

  @override
  Future<Authenticatable?> retrieveByToken(
      dynamic identifier, String token) async {
    final row = await connection
        .table(table)
        .where('id', identifier)
        .where('remember_token', token)
        .firstAsync();
    return row == null ? null : _hydrate(row);
  }

  @override
  Future<Authenticatable?> retrieveByCredentials(
      Map<String, dynamic> credentials) async {
    final query = connection.table(table);
    var hasCriteria = false;
    credentials.forEach((key, value) {
      if (key == 'password' || key.contains('password')) return;
      query.where(key, value);
      hasCriteria = true;
    });
    if (!hasCriteria) return null;
    final row = await query.firstAsync();
    return row == null ? null : _hydrate(row);
  }

  @override
  bool validateCredentials(Authenticatable user, Map<String, dynamic> credentials) {
    final plain = credentials['password']?.toString();
    final hashed = user.getAuthPassword();
    if (plain == null || hashed == null) return false;
    return hasher.check(plain, hashed);
  }
}
