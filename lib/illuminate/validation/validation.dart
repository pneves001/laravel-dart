/// Illuminate\Validation ported to Dart.
library;

import 'dart:async';

import '../support/support.dart';

/// Exception thrown when validation fails (`Illuminate\Validation\ValidationException`).
class ValidationException implements Exception {
  final Validator validator;
  final int status;
  final String? redirectTo;

  ValidationException(this.validator, {this.status = 422, this.redirectTo});

  Map<String, List<String>> errors() => validator.errors().getMessages();

  String get message =>
      validator.errors().first() ?? 'The given data was invalid.';

  @override
  String toString() => 'ValidationException: $message';
}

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

/// Presence verifier contract for `unique` / `exists` rules.
abstract class PresenceVerifier {
  FutureOr<int> getCount(String collection, String column, dynamic value,
      [dynamic excludeId, String? idColumn]);
}

/// Laravel Validator (`Illuminate\Validation\Validator`).
class Validator {
  final Map<String, dynamic> data;
  final Map<String, List<dynamic>> rules;
  final Map<String, String> customMessages;
  final Map<String, String> customAttributes;
  final PresenceVerifier? presenceVerifier;

  final MessageBag _errors = MessageBag();
  final Map<String, dynamic> _validated = {};
  bool _hasRun = false;

  Validator(
    Map<String, dynamic> data,
    Map<String, dynamic> rules, {
    this.customMessages = const {},
    this.customAttributes = const {},
    this.presenceVerifier,
  })  : data = Map<String, dynamic>.from(data),
        rules = rules.map((k, v) => MapEntry(k, _normalizeRules(v)));

  static List<dynamic> _normalizeRules(dynamic ruleSpec) {
    if (ruleSpec is String) {
      return ruleSpec.split('|').where((r) => r.isNotEmpty).toList();
    }
    if (ruleSpec is Iterable) {
      return ruleSpec.toList();
    }
    return [ruleSpec];
  }

  Future<bool> passes() async {
    _errors.getMessages().clear();
    final bag = MessageBag();
    _validated.clear();

    for (final entry in rules.entries) {
      final attribute = entry.key;
      final ruleList = entry.value;
      final hasField = Arr.has(data, attribute);
      final val = Arr.get(data, attribute);
      final isNullable = ruleList.contains('nullable');
      final isRequired = ruleList.contains('required');

      if (!hasField && !isRequired) {
        continue;
      }

      if (val == null && isNullable && !isRequired) {
        _validated[attribute] = null;
        continue;
      }

      var attributeFailed = false;
      for (final rule in ruleList) {
        if (rule == 'nullable' || rule == 'sometimes' || rule == 'bail') {
          continue;
        }
        final error = await _validateRule(attribute, val, rule);
        if (error != null) {
          bag.add(attribute, error);
          attributeFailed = true;
          if (ruleList.contains('bail')) break;
        }
      }

      if (!attributeFailed && hasField) {
        _validated[attribute] = val;
      }
    }

    // Replace _errors contents
    _errors.getMessages().forEach((_, __) {});
    for (final key in bag.keys()) {
      for (final msg in bag.get(key)) {
        _errors.add(key, msg);
      }
    }
    _hasRun = true;
    return !bag.any();
  }

  Future<bool> fails() async => !(await passes());

  MessageBag errors() => _errors;

  Future<Map<String, dynamic>> validate() async {
    if (!_hasRun) {
      await passes();
    }
    if (_errors.any()) {
      throw ValidationException(this);
    }
    return Map<String, dynamic>.from(_validated);
  }

  Map<String, dynamic> validated() {
    if (!_hasRun) {
      throw StateError('Validator must run before calling validated().');
    }
    if (_errors.any()) {
      throw ValidationException(this);
    }
    return Map<String, dynamic>.from(_validated);
  }

  Future<String?> _validateRule(String attribute, dynamic val, dynamic rule) async {
    final attrLabel = customAttributes[attribute] ?? attribute.replaceAll('_', ' ');

    if (rule is CustomValidationRule) {
      final ok = await rule(attribute, val, const [], data);
      return ok ? null : _message(attribute, 'custom', 'The $attrLabel is invalid.');
    }

    final ruleStr = rule.toString();
    final colonIdx = ruleStr.indexOf(':');
    final name = colonIdx == -1 ? ruleStr : ruleStr.substring(0, colonIdx);
    final params =
        colonIdx == -1 ? const <String>[] : ruleStr.substring(colonIdx + 1).split(',');

    if (name == 'required') {
      if (blank(val)) {
        return _message(attribute, 'required', 'The $attrLabel field is required.');
      }
      return null;
    }

    // Other rules skip when null if nullable
    if (val == null) return null;

    switch (name) {
      case 'string':
        if (val is! String) {
          return _message(attribute, 'string', 'The $attrLabel field must be a string.');
        }
      case 'integer':
        final ok = val is int || (val is String && int.tryParse(val) != null);
        if (!ok) {
          return _message(attribute, 'integer', 'The $attrLabel field must be an integer.');
        }
      case 'numeric':
        final ok = val is num || (val is String && num.tryParse(val) != null);
        if (!ok) {
          return _message(attribute, 'numeric', 'The $attrLabel field must be a number.');
        }
      case 'boolean':
        const allowed = {true, false, 0, 1, '0', '1', 'true', 'false'};
        if (!allowed.contains(val)) {
          return _message(attribute, 'boolean', 'The $attrLabel field must be true or false.');
        }
      case 'array':
        if (val is! List && val is! Map) {
          return _message(attribute, 'array', 'The $attrLabel field must be an array.');
        }
      case 'email':
        final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
        if (val is! String || !emailRegex.hasMatch(val)) {
          return _message(attribute, 'email', 'The $attrLabel field must be a valid email address.');
        }
      case 'url':
        final uri = Uri.tryParse(val.toString());
        if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
          return _message(attribute, 'url', 'The $attrLabel field must be a valid URL.');
        }
      case 'uuid':
        final uuidRegex = RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
            caseSensitive: false);
        if (!uuidRegex.hasMatch(val.toString())) {
          return _message(attribute, 'uuid', 'The $attrLabel field must be a valid UUID.');
        }
      case 'min':
        final minVal = num.parse(params.first);
        if (val is num) {
          if (val < minVal) {
            return _message(attribute, 'min', 'The $attrLabel field must be at least $minVal.');
          }
        } else if (val is String) {
          if (val.length < minVal) {
            return _message(attribute, 'min',
                'The $attrLabel field must be at least $minVal characters.');
          }
        } else if (val is Iterable) {
          if (val.length < minVal) {
            return _message(attribute, 'min',
                'The $attrLabel field must have at least $minVal items.');
          }
        }
      case 'max':
        final maxVal = num.parse(params.first);
        if (val is num) {
          if (val > maxVal) {
            return _message(attribute, 'max',
                'The $attrLabel field must not be greater than $maxVal.');
          }
        } else if (val is String) {
          if (val.length > maxVal) {
            return _message(attribute, 'max',
                'The $attrLabel field must not be greater than $maxVal characters.');
          }
        } else if (val is Iterable) {
          if (val.length > maxVal) {
            return _message(attribute, 'max',
                'The $attrLabel field must not have more than $maxVal items.');
          }
        }
      case 'in':
        if (!params.contains(val.toString())) {
          return _message(attribute, 'in', 'The selected $attrLabel is invalid.');
        }
      case 'not_in':
        if (params.contains(val.toString())) {
          return _message(attribute, 'not_in', 'The selected $attrLabel is invalid.');
        }
      case 'confirmed':
        final confirmation = data['${attribute}_confirmation'];
        if (val != confirmation) {
          return _message(attribute, 'confirmed',
              'The $attrLabel field confirmation does not match.');
        }
      case 'same':
        if (val != data[params.first]) {
          return _message(attribute, 'same',
              'The $attrLabel field must match ${params.first}.');
        }
      case 'regex':
        final pattern = RegExp(params.join(','));
        if (!pattern.hasMatch(val.toString())) {
          return _message(attribute, 'regex', 'The $attrLabel field format is invalid.');
        }
      case 'date':
        if (DateTime.tryParse(val.toString()) == null) {
          return _message(attribute, 'date', 'The $attrLabel field must be a valid date.');
        }
      case 'unique':
        if (presenceVerifier != null) {
          final table = params.first;
          final column = params.length > 1 ? params[1] : attribute;
          final excludeId = params.length > 2 ? params[2] : null;
          final count = await presenceVerifier!.getCount(table, column, val, excludeId);
          if (count > 0) {
            return _message(attribute, 'unique', 'The $attrLabel has already been taken.');
          }
        }
      case 'exists':
        if (presenceVerifier != null) {
          final table = params.first;
          final column = params.length > 1 ? params[1] : attribute;
          final count = await presenceVerifier!.getCount(table, column, val);
          if (count == 0) {
            return _message(attribute, 'exists', 'The selected $attrLabel is invalid.');
          }
        }
    }
    return null;
  }

  String _message(String attribute, String rule, String fallback) {
    return customMessages['$attribute.$rule'] ??
        customMessages[rule] ??
        fallback;
  }
}

/// Validation Factory (`Illuminate\Validation\Factory`).
class ValidationFactory {
  PresenceVerifier? presenceVerifier;

  ValidationFactory({this.presenceVerifier});

  Validator make(
    Map<String, dynamic> data,
    Map<String, dynamic> rules, {
    Map<String, String> messages = const {},
    Map<String, String> attributes = const {},
  }) {
    return Validator(
      data,
      rules,
      customMessages: messages,
      customAttributes: attributes,
      presenceVerifier: presenceVerifier,
    );
  }
}
