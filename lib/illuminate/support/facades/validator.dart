import '../../validation/validation.dart';
import 'helpers.dart';

class ValidatorFacade {
  ValidatorFacade._();
  static Validator make(
    Map<String, dynamic> data,
    Map<String, dynamic> rules, {
    Map<String, String> messages = const {},
  }) =>
      app().validation.make(data, rules, messages: messages);
}
