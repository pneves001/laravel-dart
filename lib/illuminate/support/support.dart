/// Illuminate\Support utilities ported to Dart:
/// Str, Arr, Env, Fluent, Optional, MessageBag, ViewErrorBag, Number, ServiceProvider, Facade, tap.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:uuid/uuid.dart';

import '../contracts/contracts.dart';

/// String manipulation helpers matching `Illuminate\Support\Str`.
class Str {
  Str._();

  static final _uuid = const Uuid();
  static final _random = Random.secure();

  static String uuid() => _uuid.v4();

  static String random([int length = 16]) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(length, (_) => chars[_random.nextInt(chars.length)]).join();
  }

  static String lower(String value) => value.toLowerCase();

  static String upper(String value) => value.toUpperCase();

  static String ucfirst(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  static String lcfirst(String value) {
    if (value.isEmpty) return value;
    return value[0].toLowerCase() + value.substring(1);
  }

  static String title(String value) {
    return value
        .split(RegExp(r'[\s_-]+'))
        .where((w) => w.isNotEmpty)
        .map((w) => ucfirst(w.toLowerCase()))
        .join(' ');
  }

  static String studly(String value) {
    return value
        .split(RegExp(r'[\s_-]+'))
        .where((w) => w.isNotEmpty)
        .map((w) => ucfirst(w))
        .join();
  }

  static String camel(String value) => lcfirst(studly(value));

  static String snake(String value, [String delimiter = '_']) {
    if (value.isEmpty) return value;
    final withSpaces = value
        .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]}$delimiter${m[2]}')
        .replaceAll(RegExp(r'[\s-]+'), delimiter);
    return withSpaces.toLowerCase();
  }

  static String kebab(String value) => snake(value, '-');

  static String slug(String title, [String separator = '-']) {
    final normalized = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'[\s-]+'), separator);
    return normalized;
  }

  static bool contains(String haystack, Object needles) {
    if (needles is String) return needles.isNotEmpty && haystack.contains(needles);
    if (needles is Iterable<String>) {
      return needles.any((n) => n.isNotEmpty && haystack.contains(n));
    }
    return false;
  }

  static bool startsWith(String haystack, Object needles) {
    if (needles is String) return needles.isNotEmpty && haystack.startsWith(needles);
    if (needles is Iterable<String>) {
      return needles.any((n) => n.isNotEmpty && haystack.startsWith(n));
    }
    return false;
  }

  static bool endsWith(String haystack, Object needles) {
    if (needles is String) return needles.isNotEmpty && haystack.endsWith(needles);
    if (needles is Iterable<String>) {
      return needles.any((n) => n.isNotEmpty && haystack.endsWith(n));
    }
    return false;
  }

  static String before(String subject, String search) {
    if (search.isEmpty) return subject;
    final idx = subject.indexOf(search);
    return idx == -1 ? subject : subject.substring(0, idx);
  }

  static String after(String subject, String search) {
    if (search.isEmpty) return subject;
    final idx = subject.indexOf(search);
    return idx == -1 ? subject : subject.substring(idx + search.length);
  }

  static String afterLast(String subject, String search) {
    if (search.isEmpty) return subject;
    final idx = subject.lastIndexOf(search);
    return idx == -1 ? subject : subject.substring(idx + search.length);
  }

  static String limit(String value, [int limit = 100, String end = '...']) {
    if (value.length <= limit) return value;
    return value.substring(0, limit).trimRight() + end;
  }

  static String finish(String value, String cap) {
    return value.endsWith(cap) ? value : '$value$cap';
  }

  static String start(String value, String prefix) {
    return value.startsWith(prefix) ? value : '$prefix$value';
  }

  static bool isMatch(String pattern, String value) {
    if (pattern == value) return true;
    final escaped = RegExp.escape(pattern).replaceAll(r'\*', '.*');
    return RegExp('^$escaped\$', dotAll: true).hasMatch(value);
  }

  /// Basic English pluralizer matching Laravel's `Str::plural` for common model/table names.
  static String plural(String value, [int count = 2]) {
    if (count == 1 || value.isEmpty) return value;
    final lower = value.toLowerCase();
    if (lower.endsWith('s') ||
        lower.endsWith('x') ||
        lower.endsWith('z') ||
        lower.endsWith('ch') ||
        lower.endsWith('sh')) {
      return '${value}es';
    }
    if (lower.endsWith('y') &&
        value.length > 1 &&
        !'aeiou'.contains(lower[lower.length - 2])) {
      return '${value.substring(0, value.length - 1)}ies';
    }
    return '${value}s';
  }

  static String singular(String value) {
    if (value.endsWith('ies') && value.length > 3) {
      return '${value.substring(0, value.length - 3)}y';
    }
    if (value.endsWith('ses') || value.endsWith('xes') || value.endsWith('zes')) {
      return value.substring(0, value.length - 2);
    }
    if (value.endsWith('s') && !value.endsWith('ss')) {
      return value.substring(0, value.length - 1);
    }
    return value;
  }

  static String replace(String search, String replace, String subject) {
    return subject.replaceAll(search, replace);
  }

  static String mask(String string, String character, int index, [int? length]) {
    if (character.isEmpty) return string;
    final start = index < 0 ? (string.length + index).clamp(0, string.length) : index.clamp(0, string.length);
    final end = length == null ? string.length : (start + length).clamp(0, string.length);
    final maskedLen = end - start;
    return string.substring(0, start) + (character * maskedLen) + string.substring(end);
  }
}

/// Array/Map dot-notation helpers matching `Illuminate\Support\Arr`.
class Arr {
  Arr._();

  static bool exists(Map<String, dynamic> map, String key) => map.containsKey(key);

  static dynamic get(Map<String, dynamic> map, String? key, [dynamic defaultValue]) {
    if (key == null) return map;
    if (map.containsKey(key)) return map[key];
    if (!key.contains('.')) return defaultValue;

    dynamic current = map;
    for (final segment in key.split('.')) {
      if (current is Map && current.containsKey(segment)) {
        current = current[segment];
      } else {
        return value(defaultValue);
      }
    }
    return current;
  }

  static void set(Map<String, dynamic> map, String key, dynamic val) {
    final keys = key.split('.');
    Map<String, dynamic> current = map;
    for (var i = 0; i < keys.length - 1; i++) {
      final k = keys[i];
      if (current[k] is! Map<String, dynamic>) {
        current[k] = <String, dynamic>{};
      }
      current = current[k] as Map<String, dynamic>;
    }
    current[keys.last] = val;
  }

  static bool has(Map<String, dynamic> map, String key) {
    if (map.containsKey(key)) return true;
    dynamic current = map;
    for (final segment in key.split('.')) {
      if (current is Map && current.containsKey(segment)) {
        current = current[segment];
      } else {
        return false;
      }
    }
    return true;
  }

  static void forget(Map<String, dynamic> map, String key) {
    if (map.containsKey(key)) {
      map.remove(key);
      return;
    }
    final parts = key.split('.');
    dynamic current = map;
    for (var i = 0; i < parts.length - 1; i++) {
      if (current is Map && current.containsKey(parts[i])) {
        current = current[parts[i]];
      } else {
        return;
      }
    }
    if (current is Map) {
      current.remove(parts.last);
    }
  }

  static Map<String, dynamic> only(Map<String, dynamic> map, Iterable<String> keys) {
    final out = <String, dynamic>{};
    for (final key in keys) {
      if (map.containsKey(key)) out[key] = map[key];
    }
    return out;
  }

  static Map<String, dynamic> except(Map<String, dynamic> map, Iterable<String> keys) {
    final excluded = keys.toSet();
    return Map.fromEntries(map.entries.where((e) => !excluded.contains(e.key)));
  }

  static Map<String, dynamic> dot(Map<String, dynamic> map, [String prepend = '']) {
    final result = <String, dynamic>{};
    for (final entry in map.entries) {
      final key = prepend.isEmpty ? entry.key : '$prepend.${entry.key}';
      if (entry.value is Map<String, dynamic> && (entry.value as Map).isNotEmpty) {
        result.addAll(dot(entry.value as Map<String, dynamic>, key));
      } else {
        result[key] = entry.value;
      }
    }
    return result;
  }

  static List<dynamic> flatten(Iterable<dynamic> list, [int depth = 1 << 30]) {
    final result = <dynamic>[];
    for (final item in list) {
      if (item is Iterable && depth > 0) {
        result.addAll(flatten(item, depth - 1));
      } else {
        result.add(item);
      }
    }
    return result;
  }

  static List<T> wrap<T>(dynamic val) {
    if (val == null) return <T>[];
    if (val is List<T>) return val;
    if (val is Iterable) return val.cast<T>().toList();
    return <T>[val as T];
  }
}

/// Environment loader & accessor matching `Illuminate\Support\Env`.
class Env {
  Env._();

  static final Map<String, String> _loaded = {};

  /// Load `.env` file into memory if present.
  static void loadFile(String filePath) {
    final file = File(filePath);
    if (!file.existsSync()) return;
    final lines = file.readAsLinesSync();
    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final eq = line.indexOf('=');
      if (eq == -1) continue;
      final key = line.substring(0, eq).trim();
      var val = line.substring(eq + 1).trim();
      if ((val.startsWith('"') && val.endsWith('"')) ||
          (val.startsWith("'") && val.endsWith("'"))) {
        val = val.substring(1, val.length - 1);
      }
      // Resolve simple ${VAR} interpolation
      val = val.replaceAllMapped(RegExp(r'\$\{([A-Za-z0-9_]+)\}'), (m) {
        final ref = m[1]!;
        return _loaded[ref] ?? Platform.environment[ref] ?? '';
      });
      _loaded[key] = val;
    }
  }

  static void set(String key, String value) => _loaded[key] = value;

  static void clear() => _loaded.clear();

  static dynamic get(String key, [dynamic defaultValue]) {
    final raw = _loaded[key] ?? Platform.environment[key];
    if (raw == null) return value(defaultValue);
    switch (raw.toLowerCase()) {
      case 'true':
      case '(true)':
        return true;
      case 'false':
      case '(false)':
        return false;
      case 'empty':
      case '(empty)':
        return '';
      case 'null':
      case '(null)':
        return null;
      default:
        return raw;
    }
  }

  static String getString(String key, [String defaultValue = '']) {
    final val = get(key);
    return val == null ? defaultValue : val.toString();
  }

  static bool getBool(String key, [bool defaultValue = false]) {
    final val = get(key);
    if (val is bool) return val;
    if (val is String) return val.toLowerCase() == 'true' || val == '1';
    return defaultValue;
  }

  static int getInt(String key, [int defaultValue = 0]) {
    final val = get(key);
    if (val is int) return val;
    if (val is String) return int.tryParse(val) ?? defaultValue;
    return defaultValue;
  }
}

/// Fluent dynamic attributes container matching `Illuminate\Support\Fluent`.
class Fluent implements Arrayable, Jsonable {
  final Map<String, dynamic> attributes;

  Fluent([Map<String, dynamic>? attributes])
      : attributes = Map<String, dynamic>.from(attributes ?? {});

  dynamic operator [](String key) => attributes[key];
  void operator []=(String key, dynamic val) => attributes[key] = val;

  T? get<T>(String key, [T? defaultValue]) {
    if (!attributes.containsKey(key)) return defaultValue;
    return attributes[key] as T?;
  }

  bool has(String key) => attributes.containsKey(key);

  @override
  Map<String, dynamic> toArray() => Map<String, dynamic>.from(attributes);

  @override
  String toJson() => jsonEncode(attributes);
}

/// Null-safe optional wrapper matching `Illuminate\Support\Optional`.
class Optional<T> {
  final T? value;
  const Optional(this.value);

  R? call<R>(R Function(T val) fn) => value == null ? null : fn(value as T);
}

/// Validation/status message bag matching `Illuminate\Support\MessageBag`.
class MessageBag implements MessageProviderContract, Arrayable, Jsonable {
  final Map<String, List<String>> _messages = {};

  MessageBag([Map<String, List<String>>? messages]) {
    if (messages != null) {
      messages.forEach((k, v) => _messages[k] = List<String>.from(v));
    }
  }

  void add(String key, String message) {
    final list = _messages.putIfAbsent(key, () => []);
    if (!list.contains(message)) {
      list.add(message);
    }
  }

  bool has(String key) => (_messages[key]?.isNotEmpty ?? false);

  bool any() => _messages.values.any((list) => list.isNotEmpty);

  bool get isEmpty => !any();

  bool get isNotEmpty => any();

  int count() => _messages.values.fold(0, (sum, list) => sum + list.length);

  List<String> get(String key) => List<String>.from(_messages[key] ?? const []);

  String? first([String? key]) {
    if (key != null) {
      final list = _messages[key];
      return (list == null || list.isEmpty) ? null : list.first;
    }
    for (final list in _messages.values) {
      if (list.isNotEmpty) return list.first;
    }
    return null;
  }

  List<String> all() => _messages.values.expand((e) => e).toList();

  List<String> keys() => _messages.keys.toList();

  @override
  Map<String, List<String>> getMessages() =>
      _messages.map((k, v) => MapEntry(k, List<String>.from(v)));

  @override
  Map<String, dynamic> toArray() => getMessages();

  @override
  String toJson() => jsonEncode(_messages);
}

/// Container for named MessageBags matching `Illuminate\Support\ViewErrorBag`.
class ViewErrorBag {
  final Map<String, MessageBag> _bags = {};

  bool hasBag([String key = 'default']) => _bags.containsKey(key);

  MessageBag getBag(String key) => _bags[key] ?? MessageBag();

  void put(String key, MessageBag bag) => _bags[key] = bag;

  bool any() => _bags.values.any((b) => b.any());

  int count() => _bags.values.fold(0, (sum, b) => sum + b.count());

  bool has(String key, [String bag = 'default']) => getBag(bag).has(key);

  String? first(String key, [String bag = 'default']) => getBag(bag).first(key);
}

/// Number formatting helpers matching `Illuminate\Support\Number`.
class Number {
  Number._();

  static String format(num number, {int? precision}) {
    if (precision != null) {
      return number.toStringAsFixed(precision);
    }
    return number.toString();
  }

  static String percentage(num number, {int precision = 0}) {
    return '${number.toStringAsFixed(precision)}%';
  }

  static String fileSize(int bytes, {int precision = 0}) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var size = bytes.toDouble();
    var unitIndex = 0;
    while (size >= 1024 && unitIndex < units.length - 1) {
      size /= 1024;
      unitIndex++;
    }
    return '${size.toStringAsFixed(unitIndex == 0 ? 0 : precision)} ${units[unitIndex]}';
  }
}

/// Base class for Laravel Service Providers (`Illuminate\Support\ServiceProvider`).
abstract class ServiceProvider {
  late dynamic app;

  void setApplication(dynamic application) {
    app = application;
  }

  /// Register bindings in the container.
  FutureOr<void> register() {}

  /// Bootstrap application services after all providers are registered.
  FutureOr<void> boot() {}
}

/// Static facade registry matching `Illuminate\Support\Facades\Facade`.
abstract class Facade {
  static dynamic _app;

  static void setFacadeApplication(dynamic app) {
    _app = app;
  }

  static dynamic getFacadeApplication() => _app;

  static T resolve<T>(Object key) {
    if (_app == null) {
      throw StateError('A facade root has not been set.');
    }
    return (_app as ContainerContract).make<T>(key);
  }
}

/// Helper functions matching Laravel's global support helpers.
T tap<T>(T value, void Function(T val) callback) {
  callback(value);
  return value;
}

dynamic value(dynamic val, [List<dynamic> args = const []]) {
  if (val is Function) {
    return Function.apply(val, args);
  }
  return val;
}

bool blank(dynamic val) {
  if (val == null) return true;
  if (val is String) return val.trim().isEmpty;
  if (val is Iterable) return val.isEmpty;
  if (val is Map) return val.isEmpty;
  return false;
}

bool filled(dynamic val) => !blank(val);

dynamic dataGet(dynamic target, String? key, [dynamic defaultValue]) {
  if (key == null) return target;
  if (target is Map<String, dynamic>) {
    return Arr.get(target, key, defaultValue);
  }
  return defaultValue;
}

void dataSet(Map<String, dynamic> target, String key, dynamic val) {
  Arr.set(target, key, val);
}
