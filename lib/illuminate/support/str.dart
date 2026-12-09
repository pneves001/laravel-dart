part of 'support.dart';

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
