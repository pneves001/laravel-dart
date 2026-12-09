part of '../telescope.dart';

/// Migration creating Telescope storage tables.
class CreateTelescopeEntriesMigration extends Migration {
  @override
  String get name => '2018_08_08_100000_create_telescope_entries_table';

  @override
  Future<void> up(SchemaBuilder schema) async {
    await schema.createAsync('telescope_entries', (table) {
      table.id('sequence');
      table.string('uuid', 36).unique();
      table.string('batch_id', 36).index();
      table.string('family_hash').nullable().index();
      table.boolean('should_display_on_index').defaultTo(1);
      table.string('type', 20).index();
      table.longText('content');
      table.timestamp('created_at').nullable().index();
    });

    await schema.createAsync('telescope_entries_tags', (table) {
      table.string('entry_uuid', 36).index();
      table.string('tag').index();
    });

    await schema.createAsync('telescope_monitoring', (table) {
      table.string('tag').primary();
    });
  }

  @override
  Future<void> down(SchemaBuilder schema) async {
    await schema.dropIfExistsAsync('telescope_entries_tags');
    await schema.dropIfExistsAsync('telescope_entries');
    await schema.dropIfExistsAsync('telescope_monitoring');
  }
}
