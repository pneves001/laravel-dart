part of '../database.dart';

/// Base Seeder class (`Illuminate\Database\Seeder`).
abstract class Seeder {
  late DatabaseConnection db;
  FutureOr<void> run();
}
