part of 'validation.dart';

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
