/// Illuminate\JsonSchema ported to Dart.
library;

part 'schema_type.dart';
part 'primitive_schema_types.dart';
part 'collection_schema_types.dart';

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
