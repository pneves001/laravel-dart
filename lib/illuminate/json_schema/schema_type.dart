part of 'json_schema.dart';

/// Fluent JSON Schema builder (`Illuminate\JsonSchema\JsonSchema`).
abstract class SchemaType {
  String? _description;
  bool isRequired = false;

  SchemaType description(String text) {
    _description = text;
    return this;
  }

  SchemaType required() {
    isRequired = true;
    return this;
  }

  Map<String, dynamic> toSchema();

  Map<String, dynamic> baseFields(String type) => {
        'type': type,
        if (_description != null) 'description': _description,
      };
}
