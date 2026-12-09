part of 'translation.dart';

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
