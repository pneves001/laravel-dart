import 'dart:io';

import 'package:laravel_dart/bootstrap/app.dart';
import 'package:laravel_dart/laravel_dart.dart';

/// Port of `artisan` CLI entrypoint.
Future<void> main(List<String> args) async {
  final app = createApplication();
  final output = CommandOutput(writeToStdout: true);
  final status = await app.artisan.run(args, output: output);
  app.terminate();
  exit(status);
}
