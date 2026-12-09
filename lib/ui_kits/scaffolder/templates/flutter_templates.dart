const String flutterAppPubspec = '''name: laravel_flutter_app
description: End-to-end Flutter application powered by Laravel Dart.
version: 0.1.0
publish_to: none

environment:
  sdk: ^3.10.0

dependencies:
  flutter:
    sdk: flutter
  laravel_dart_flutter:
    path: ../lib/ui_kits/flutter
''';

String flutterBackendConfig({
  required String baseUrl,
  required String reverbHost,
  required int reverbPort,
  required String reverbAppKey,
}) =>
    '''class BackendConfig {
  BackendConfig._();

  static const String baseUrl = '$baseUrl';
  static const String reverbHost = '$reverbHost';
  static const int reverbPort = $reverbPort;
  static const String reverbAppKey = '$reverbAppKey';
}
''';

const String flutterMainDart = '''import 'package:flutter/material.dart';
import 'package:laravel_dart_flutter/laravel_dart_flutter.dart';

import 'config/backend.dart';

void main() {
  runApp(
    const LaravelApp(
      title: 'Laravel Dart',
      baseUrl: BackendConfig.baseUrl,
      reverbHost: BackendConfig.reverbHost,
      reverbPort: BackendConfig.reverbPort,
      reverbAppKey: BackendConfig.reverbAppKey,
    ),
  );
}
''';
