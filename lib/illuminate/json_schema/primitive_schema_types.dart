part of 'json_schema.dart';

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
