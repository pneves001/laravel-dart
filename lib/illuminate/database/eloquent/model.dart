part of '../database.dart';

/// Eloquent ORM base Model (`Illuminate\Database\Eloquent\Model`).
abstract class Model with ModelRelations implements Arrayable, Jsonable {
  static DatabaseConnection? defaultConnection;

  @override
  final Map<String, dynamic> attributes = {};
  final Map<String, dynamic> original = {};
  bool exists = false;
  bool timestamps = true;

  String get table => Str.snake(Str.plural(runtimeType.toString()));
  String get primaryKey => 'id';
  List<String> get fillable => const [];
  List<String> get hidden => const [];
  Map<String, String> get casts => const {};

  @override
  DatabaseConnection get connection {
    final conn = defaultConnection;
    if (conn == null) {
      throw StateError('No database connection set on Eloquent Model.');
    }
    return conn;
  }

  Model([Map<String, dynamic>? initialAttributes]) {
    if (initialAttributes != null) {
      fill(initialAttributes);
    }
  }

  void fill(Map<String, dynamic> attrs) {
    final allowed = fillable;
    attrs.forEach((key, val) {
      if (allowed.isEmpty || allowed.contains(key)) {
        setAttribute(key, val);
      }
    });
  }

  void forceFill(Map<String, dynamic> attrs) {
    attrs.forEach(setAttribute);
  }

  dynamic getAttribute(String key) {
    final raw = attributes[key];
    final cast = casts[key];
    if (raw == null || cast == null) return raw;
    switch (cast) {
      case 'int':
      case 'integer':
        return raw is int ? raw : int.tryParse(raw.toString());
      case 'bool':
      case 'boolean':
        return raw == true || raw == 1 || raw == '1';
      case 'datetime':
        return raw is DateTime ? raw : DateTime.tryParse(raw.toString());
      default:
        return raw;
    }
  }

  void setAttribute(String key, dynamic val) {
    if (val is DateTime) {
      attributes[key] = val.toIso8601String();
    } else {
      attributes[key] = val;
    }
  }

  dynamic operator [](String key) => getAttribute(key);
  void operator []=(String key, dynamic val) => setAttribute(key, val);

  dynamic get id => attributes[primaryKey];

  bool get isDirty => attributes.entries
      .any((e) => !original.containsKey(e.key) || original[e.key] != e.value);

  bool save() {
    final now = DateTime.now().toIso8601String();
    if (timestamps) {
      if (!exists && !attributes.containsKey('created_at')) {
        attributes['created_at'] = now;
      }
      attributes['updated_at'] = now;
    }

    if (exists && attributes[primaryKey] != null) {
      final dirty = <String, dynamic>{};
      attributes.forEach((k, v) {
        if (k != primaryKey && original[k] != v) dirty[k] = v;
      });
      if (dirty.isNotEmpty) {
        connection
            .table(table)
            .where(primaryKey, attributes[primaryKey])
            .update(dirty);
      }
    } else {
      final insertAttrs = Map<String, dynamic>.from(attributes);
      final newId = connection.table(table).insert(insertAttrs);
      if (!attributes.containsKey(primaryKey) && newId > 0) {
        attributes[primaryKey] = newId;
      }
      exists = true;
    }

    original
      ..clear()
      ..addAll(attributes);
    return true;
  }

  Future<bool> saveAsync() async {
    final now = DateTime.now().toIso8601String();
    if (timestamps) {
      if (!exists && !attributes.containsKey('created_at')) {
        attributes['created_at'] = now;
      }
      attributes['updated_at'] = now;
    }

    if (exists && attributes[primaryKey] != null) {
      final dirty = <String, dynamic>{};
      attributes.forEach((k, v) {
        if (k != primaryKey && original[k] != v) dirty[k] = v;
      });
      if (dirty.isNotEmpty) {
        await connection
            .table(table)
            .where(primaryKey, attributes[primaryKey])
            .updateAsync(dirty);
      }
    } else {
      final insertAttrs = Map<String, dynamic>.from(attributes);
      final newId = await connection.table(table).insertAsync(insertAttrs);
      if (!attributes.containsKey(primaryKey) && newId > 0) {
        attributes[primaryKey] = newId;
      }
      exists = true;
    }

    original
      ..clear()
      ..addAll(attributes);
    return true;
  }

  bool deleteModel() {
    if (!exists || attributes[primaryKey] == null) return false;
    final deleted = connection
        .table(table)
        .where(primaryKey, attributes[primaryKey])
        .delete();
    if (deleted > 0) {
      exists = false;
      return true;
    }
    return false;
  }

  void hydrateFromRow(Map<String, dynamic> row) {
    attributes
      ..clear()
      ..addAll(row);
    original
      ..clear()
      ..addAll(row);
    exists = true;
  }

  @override
  Map<String, dynamic> toArray() {
    final hiddenSet = hidden.toSet();
    final out = <String, dynamic>{};
    attributes.forEach((k, v) {
      if (!hiddenSet.contains(k)) out[k] = v;
    });
    return out;
  }

  @override
  String toJson() => jsonEncodeHelper(toArray());

  static String jsonEncodeHelper(Map<String, dynamic> map) {
    final entries =
        map.entries.map((e) => '"${_esc(e.key)}":${_val(e.value)}').join(',');
    return '{$entries}';
  }

  static String _esc(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('"', r'\"');

  static String _val(dynamic v) {
    if (v == null) return 'null';
    if (v is bool || v is num) return '$v';
    return '"${_esc(v.toString())}"';
  }
}
