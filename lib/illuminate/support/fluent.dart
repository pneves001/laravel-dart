part of 'support.dart';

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
