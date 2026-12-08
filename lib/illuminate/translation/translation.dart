/// Illuminate\Translation ported to Dart.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../support/support.dart';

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

/// JSON/file translation loader (`Illuminate\Translation\FileLoader`).
class FileLoader implements TranslationLoader {
  final String path;
  FileLoader(this.path);

  @override
  Map<String, dynamic> load(String locale, String group, [String? namespace]) {
    final file = File(p.join(path, locale, '$group.json'));
    if (!file.existsSync()) {
      final rootJson = File(p.join(path, '$locale.json'));
      if (group == '*' && rootJson.existsSync()) {
        return jsonDecode(rootJson.readAsStringSync()) as Map<String, dynamic>;
      }
      return {};
    }
    return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  }
}

/// Translator (`Illuminate\Translation\Translator`).
class Translator {
  final TranslationLoader loader;
  String locale;
  String fallback;
  final Map<String, Map<String, Map<String, dynamic>>> _loaded = {};

  Translator(this.loader, this.locale, {this.fallback = 'en'});

  String getLocale() => locale;
  void setLocale(String newLocale) => locale = newLocale;
  String getFallback() => fallback;
  void setFallback(String newFallback) => fallback = newFallback;

  String get(
    String key, {
    Map<String, dynamic> replace = const {},
    String? locale,
    bool fallback = true,
  }) {
    final loc = locale ?? this.locale;
    final segments = key.split('.');
    final group = segments.length > 1 ? segments.first : '*';
    final itemKey = segments.length > 1 ? segments.sublist(1).join('.') : key;

    var line = _getLine(loc, group, itemKey);
    if (line == null && fallback && loc != this.fallback) {
      line = _getLine(this.fallback, group, itemKey);
    }
    if (line == null) return key;

    return _makeReplacements(line.toString(), replace);
  }

  String choice(
    String key,
    num number, {
    Map<String, dynamic> replace = const {},
    String? locale,
  }) {
    final line = get(key, replace: {'count': number, ...replace}, locale: locale);
    final parts = line.split('|');
    if (parts.length == 1) return line;
    final selected = number == 1 ? parts.first.trim() : parts.last.trim();
    return _makeReplacements(selected, {'count': number, ...replace});
  }

  dynamic _getLine(String loc, String group, String itemKey) {
    _loaded.putIfAbsent(loc, () => {});
    if (!_loaded[loc]!.containsKey(group)) {
      _loaded[loc]![group] = loader.load(loc, group);
    }
    return Arr.get(_loaded[loc]![group]!, itemKey);
  }

  String _makeReplacements(String line, Map<String, dynamic> replace) {
    var result = line;
    replace.forEach((key, val) {
      final strVal = val.toString();
      result = result
          .replaceAll(':$key', strVal)
          .replaceAll(':${Str.ucfirst(key)}', Str.ucfirst(strVal))
          .replaceAll(':${key.toUpperCase()}', strVal.toUpperCase());
    });
    return result;
  }
}
