/// Illuminate\JsonSchema ported to Dart.
library;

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

class StringSchemaType extends SchemaType {
  int? _minLength;
  int? _maxLength;
  List<String>? _enumValues;

  StringSchemaType min(int length) {
    _minLength = length;
    return this;
  }

  StringSchemaType max(int length) {
    _maxLength = length;
    return this;
  }

  StringSchemaType enumValues(List<String> values) {
    _enumValues = values;
    return this;
  }

  @override
  Map<String, dynamic> toSchema() => {
        ...baseFields('string'),
        if (_minLength != null) 'minLength': _minLength,
        if (_maxLength != null) 'maxLength': _maxLength,
        if (_enumValues != null) 'enum': _enumValues,
      };
}

class IntegerSchemaType extends SchemaType {
  int? _minimum;
  int? _maximum;

  IntegerSchemaType min(int value) {
    _minimum = value;
    return this;
  }

  IntegerSchemaType max(int value) {
    _maximum = value;
    return this;
  }

  @override
  Map<String, dynamic> toSchema() => {
        ...baseFields('integer'),
        if (_minimum != null) 'minimum': _minimum,
        if (_maximum != null) 'maximum': _maximum,
      };
}

class NumberSchemaType extends SchemaType {
  @override
  Map<String, dynamic> toSchema() => baseFields('number');
}

class BooleanSchemaType extends SchemaType {
  @override
  Map<String, dynamic> toSchema() => baseFields('boolean');
}

class ArraySchemaType extends SchemaType {
  SchemaType? _items;

  ArraySchemaType items(SchemaType itemType) {
    _items = itemType;
    return this;
  }

  @override
  Map<String, dynamic> toSchema() => {
        ...baseFields('array'),
        if (_items != null) 'items': _items!.toSchema(),
      };
}

class ObjectSchemaType extends SchemaType {
  final Map<String, SchemaType> _properties;
  bool _additionalProperties = false;

  ObjectSchemaType([Map<String, SchemaType>? properties])
      : _properties = properties ?? {};

  ObjectSchemaType withoutAdditionalProperties() {
    _additionalProperties = false;
    return this;
  }

  @override
  Map<String, dynamic> toSchema() {
    final req = _properties.entries
        .where((e) => e.value.isRequired)
        .map((e) => e.key)
        .toList();
    return {
      ...baseFields('object'),
      'properties': _properties.map((k, v) => MapEntry(k, v.toSchema())),
      if (req.isNotEmpty) 'required': req,
      'additionalProperties': _additionalProperties,
    };
  }
}

/// Entry-point factory matching `Illuminate\JsonSchema\JsonSchema`.
class JsonSchema {
  const JsonSchema();

  StringSchemaType string() => StringSchemaType();
  IntegerSchemaType integer() => IntegerSchemaType();
  NumberSchemaType number() => NumberSchemaType();
  BooleanSchemaType boolean() => BooleanSchemaType();
  ArraySchemaType array() => ArraySchemaType();
  ObjectSchemaType object(Map<String, SchemaType> properties) =>
      ObjectSchemaType(properties);
}
