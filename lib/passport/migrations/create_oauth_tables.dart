part of '../passport.dart';

/// Migration creating Passport's OAuth2 tables.
class CreateOauthTablesMigration extends Migration {
  @override
  String get name => '2016_06_01_000001_create_oauth_tables';

  @override
  Future<void> up(SchemaBuilder schema) async {
    await schema.createAsync('oauth_clients', (table) {
      table.id();
      table.foreignId('user_id').nullable().index();
      table.string('name');
      table.string('secret', 100).nullable();
      table.string('provider').nullable();
      table.text('redirect');
      table.boolean('personal_access_client');
      table.boolean('password_client');
      table.boolean('revoked');
      table.timestamps();
    });

    await schema.createAsync('oauth_personal_access_clients', (table) {
      table.id();
      table.foreignId('client_id').index();
      table.timestamps();
    });

    await schema.createAsync('oauth_auth_codes', (table) {
      table.string('id', 100).primary();
      table.foreignId('user_id').index();
      table.foreignId('client_id');
      table.text('scopes').nullable();
      table.string('code_challenge').nullable();
      table.string('code_challenge_method', 16).nullable();
      table.boolean('revoked');
      table.timestamp('expires_at').nullable();
    });

    await schema.createAsync('oauth_access_tokens', (table) {
      table.string('id', 100).primary();
      table.foreignId('user_id').nullable().index();
      table.foreignId('client_id');
      table.string('name').nullable();
      table.text('scopes').nullable();
      table.boolean('revoked');
      table.timestamps();
      table.timestamp('expires_at').nullable();
    });

    await schema.createAsync('oauth_refresh_tokens', (table) {
      table.string('id', 100).primary();
      table.string('access_token_id', 100).index();
      table.boolean('revoked');
      table.timestamp('expires_at').nullable();
    });
  }

  @override
  Future<void> down(SchemaBuilder schema) async {
    await schema.dropIfExistsAsync('oauth_refresh_tokens');
    await schema.dropIfExistsAsync('oauth_access_tokens');
    await schema.dropIfExistsAsync('oauth_auth_codes');
    await schema.dropIfExistsAsync('oauth_personal_access_clients');
    await schema.dropIfExistsAsync('oauth_clients');
  }
}
