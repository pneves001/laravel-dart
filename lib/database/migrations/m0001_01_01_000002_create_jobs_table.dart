import '../../laravel_dart.dart';

/// Port of `database/migrations/0001_01_01_000002_create_jobs_table.php`.
class CreateJobsTable extends Migration {
  @override
  String get name => '0001_01_01_000002_create_jobs_table';

  @override
  void up(SchemaBuilder schema) {
    schema.create('jobs', (table) {
      table.id();
      table.string('queue').index();
      table.longText('payload');
      table.unsignedSmallInteger('attempts');
      table.unsignedInteger('reserved_at').nullable();
      table.unsignedInteger('available_at');
      table.unsignedInteger('created_at');
    });

    schema.create('job_batches', (table) {
      table.string('id').primary();
      table.string('name');
      table.integer('total_jobs');
      table.integer('pending_jobs');
      table.integer('failed_jobs');
      table.longText('failed_job_ids');
      table.mediumText('options').nullable();
      table.integer('cancelled_at').nullable();
      table.integer('created_at');
      table.integer('finished_at').nullable();
    });

    schema.create('failed_jobs', (table) {
      table.id();
      table.string('uuid').unique();
      table.string('connection');
      table.string('queue');
      table.longText('payload');
      table.longText('exception');
      table.timestamp('failed_at').useCurrent();
      table.index(['connection', 'queue', 'failed_at']);
    });
  }

  @override
  void down(SchemaBuilder schema) {
    schema.dropIfExists('jobs');
    schema.dropIfExists('job_batches');
    schema.dropIfExists('failed_jobs');
  }
}
