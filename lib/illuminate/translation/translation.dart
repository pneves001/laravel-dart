/// Illuminate\Translation ported to Dart.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../support/support.dart';

part 'file_loader.dart';
part 'translator.dart';

/// Contract for loading translation lines.
abstract class TranslationLoader {
  Map<String, dynamic> load(String locale, String group, [String? namespace]);
}

/// In-memory translation loader (`Illuminate\Translation\ArrayLoader`).
class ArrayLoader implements TranslationLoader {
  final Map<String, Map<String, Map<String, Map<String, dynamic>>>> _messages =
      {};

  void addMessages(String locale, String group, Map<String, dynamic> messages,
      [String namespace = '*']) {
    final nsMap = _messages.putIfAbsent(namespace, () => {});
    final locMap = nsMap.putIfAbsent(locale, () => {});
    final groupMap = locMap.putIfAbsent(group, () => {});
    groupMap.addAll(messages);
  }

  @override
  Map<String, dynamic> load(String locale, String group, [String? namespace]) {
    final ns = namespace ?? '*';
    return Map<String, dynamic>.from(
        _messages[ns]?[locale]?[group] ?? const <String, dynamic>{});
  }
}
