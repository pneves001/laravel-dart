import '../../../illuminate/database/database.dart';

/// Database migration creating tables required for UI Kits, 2FA, Teams, API Tokens, and Appearance.
class CreateUiKitTablesMigration extends Migration {
  @override
  String get name => '2026_01_01_000010_create_ui_kit_tables';

  @override
  Future<void> up(SchemaBuilder schema) async {
    await schema.createAsync('two_factor_credentials', (table) {
      table.id();
      table.foreignId('user_id').unique();
      table.text('secret');
      table.text('recovery_codes');
      table.timestamp('confirmed_at').nullable();
      table.timestamps();
    });

    await schema.createAsync('personal_access_tokens', (table) {
      table.id();
      table.string('tokenable_type');
      table.foreignId('tokenable_id').index();
      table.string('name');
      table.string('token', 64).unique();
      table.text('abilities').nullable();
      table.timestamp('last_used_at').nullable();
      table.timestamp('expires_at').nullable();
      table.timestamps();
    });

    await schema.createAsync('teams', (table) {
      table.id();
      table.foreignId('user_id').index();
      table.string('name');
      table.boolean('personal_team');
      table.timestamps();
    });

    await schema.createAsync('team_user', (table) {
      table.id();
      table.foreignId('team_id').index();
      table.foreignId('user_id').index();
      table.string('role', 40).nullable();
      table.timestamps();
    });

    await schema.createAsync('team_invitations', (table) {
      table.id();
      table.foreignId('team_id').index();
      table.string('email');
      table.string('role', 40).nullable();
      table.timestamps();
    });

    await schema.createAsync('user_preferences', (table) {
      table.id();
      table.foreignId('user_id').unique();
      table.foreignId('current_team_id').nullable();
      table.string('appearance', 20).defaultTo('system');
      table.string('profile_photo_path').nullable();
      table.timestamps();
    });
  }

  @override
  Future<void> down(SchemaBuilder schema) async {
    await schema.dropIfExistsAsync('user_preferences');
    await schema.dropIfExistsAsync('team_invitations');
    await schema.dropIfExistsAsync('team_user');
    await schema.dropIfExistsAsync('teams');
    await schema.dropIfExistsAsync('personal_access_tokens');
    await schema.dropIfExistsAsync('two_factor_credentials');
  }
}
