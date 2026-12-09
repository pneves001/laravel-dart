part of 'json_schema.dart';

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
