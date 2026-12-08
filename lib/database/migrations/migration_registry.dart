import '../../laravel_dart.dart';
import 'm0001_01_01_000000_create_users_table.dart';
import 'm0001_01_01_000001_create_cache_table.dart';
import 'm0001_01_01_000002_create_jobs_table.dart';

/// Ordered registry of all database migrations.
List<Migration> appMigrations() => [
      CreateUsersTable(),
      CreateCacheTable(),
      CreateJobsTable(),
    ];
