import '../../laravel_dart.dart';

/// Port of `database/migrations/0001_01_01_000000_create_users_table.php`.
class CreateUsersTable extends Migration {
  @override
  String get name => '0001_01_01_000000_create_users_table';

  @override
  void up(SchemaBuilder schema) {
    schema.create('users', (table) {
      table.id();
      table.string('name');
      table.string('email').unique();
      table.timestamp('email_verified_at').nullable();
      table.string('password');
      table.rememberToken();
      table.timestamps();
    });

    schema.create('password_reset_tokens', (table) {
      table.string('email').primary();
      table.string('token');
      table.timestamp('created_at').nullable();
    });

    schema.create('sessions', (table) {
      table.string('id').primary();
      table.foreignId('user_id').nullable().index();
      table.string('ip_address', 45).nullable();
      table.text('user_agent').nullable();
      table.longText('payload');
      table.integer('last_activity').index();
    });
  }

  @override
  void down(SchemaBuilder schema) {
    schema.dropIfExists('users');
    schema.dropIfExists('password_reset_tokens');
    schema.dropIfExists('sessions');
  }
}
