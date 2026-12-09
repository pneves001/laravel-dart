part of '../database.dart';

/// Base Migration class (`Illuminate\Database\Migrations\Migration`).
abstract class Migration {
  String get name;
  FutureOr<void> up(SchemaBuilder schema);
  FutureOr<void> down(SchemaBuilder schema);
}
