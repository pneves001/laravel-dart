part of 'support.dart';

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
