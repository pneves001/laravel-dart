import '../../laravel_dart.dart';

/// Port of `database/migrations/0001_01_01_000001_create_cache_table.php`.
class CreateCacheTable extends Migration {
  @override
  String get name => '0001_01_01_000001_create_cache_table';

  @override
  void up(SchemaBuilder schema) {
    schema.create('cache', (table) {
      table.string('key').primary();
      table.mediumText('value');
      table.bigInteger('expiration').index();
    });

    schema.create('cache_locks', (table) {
      table.string('key').primary();
      table.string('owner');
      table.bigInteger('expiration').index();
    });
  }

  @override
  void down(SchemaBuilder schema) {
    schema.dropIfExists('cache');
    schema.dropIfExists('cache_locks');
  }
}
