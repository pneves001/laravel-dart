part of 'validation.dart';

typedef CustomValidationRule = FutureOr<bool> Function(
    String attribute, dynamic value, List<String> parameters, Map<String, dynamic> data);

/// Fluent Rule builder helpers (`Illuminate\Validation\Rule`).
class Rule {
  Rule._();

  static String inValues(Iterable<Object> values) => 'in:${values.join(',')}';
  static String notInValues(Iterable<Object> values) => 'not_in:${values.join(',')}';
  static String unique(String table, [String? column]) =>
      column == null ? 'unique:$table' : 'unique:$table,$column';
  static String exists(String table, [String? column]) =>
      column == null ? 'exists:$table' : 'exists:$table,$column';
}
