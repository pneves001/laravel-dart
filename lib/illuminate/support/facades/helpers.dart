import '../../contracts/contracts.dart';
import '../../foundation/foundation.dart';
import '../../routing/routing.dart';
import '../../support/support.dart';
import '../../testing/testing.dart';
import '../../view/view.dart';

// ---------------------------------------------------------------------------
// Global Laravel Helper Functions
// ---------------------------------------------------------------------------

Application app() => Facade.resolve<Application>(Application);

dynamic config(String key, [dynamic defaultValue]) =>
    app().config.getAny(key, defaultValue);

dynamic env(String key, [dynamic defaultValue]) => Env.get(key, defaultValue);

View view(String name, [Map<String, dynamic> data = const {}]) =>
    app().view.make(name, data);

ResponseFactory response() => app().responseFactory;

Redirector redirect() => app().redirect;

String route(
  String name, [
  Map<String, dynamic> parameters = const {},
  bool absolute = true,
]) =>
    app().url.route(name, parameters, absolute);

String url(String path, [Map<String, dynamic> query = const {}]) =>
    app().url.to(path, query);

String bcrypt(String value, [Map<String, dynamic> options = const {}]) =>
    app().hash.make(value, options);

DateTime now() => DateTime.now();

Faker fake([int? seed]) => Faker(seed);

String trans(
  String key, {
  Map<String, dynamic> replace = const {},
  String? locale,
}) =>
    app().translator.get(key, replace: replace, locale: locale);

Never abort(int code, [String message = '']) => throw HttpException(code, message);

void abortIf(bool condition, int code, [String message = '']) {
  if (condition) abort(code, message);
}

void abortUnless(bool condition, int code, [String message = '']) {
  if (!condition) abort(code, message);
}
