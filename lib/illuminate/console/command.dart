part of 'console.dart';

/// Base Artisan Command (`Illuminate\Console\Command`).
abstract class Command {
  String get signature;
  String get description => '';

  String get name => signature.split(RegExp(r'\s+')).first;

  late CommandOutput output;
  late ArgResults _parsedArgs;
  dynamic app;

  ArgParser buildParser() {
    final parser = ArgParser(allowTrailingOptions: true);
    for (final token in signature.split(RegExp(r'\s+')).skip(1)) {
      if (token.startsWith('{--') && token.endsWith('}')) {
        final inner = token.substring(3, token.length - 1);
        if (inner.endsWith('=')) {
          parser.addOption(inner.substring(0, inner.length - 1));
        } else {
          parser.addFlag(inner, negatable: false);
        }
      }
    }
    return parser;
  }

  List<String> get _positionalNames {
    final names = <String>[];
    for (final token in signature.split(RegExp(r'\s+')).skip(1)) {
      if (token.startsWith('{') &&
          !token.startsWith('{--') &&
          token.endsWith('}')) {
        var name = token.substring(1, token.length - 1);
        if (name.endsWith('?')) name = name.substring(0, name.length - 1);
        names.add(name);
      }
    }
    return names;
  }

  String? argument(String name) {
    final idx = _positionalNames.indexOf(name);
    if (idx == -1 || idx >= _parsedArgs.rest.length) return null;
    return _parsedArgs.rest[idx];
  }

  dynamic option(String name) =>
      _parsedArgs.options.contains(name) ? _parsedArgs[name] : null;

  void info(String msg) => output.info(msg);
  void comment(String msg) => output.comment(msg);
  void warn(String msg) => output.warn(msg);
  void error(String msg) => output.error(msg);
  void line(String msg) => output.line(msg);

  FutureOr<int> handle();

  Future<int> run(List<String> args, CommandOutput out, dynamic application) async {
    output = out;
    app = application;
    final parser = buildParser();
    _parsedArgs = parser.parse(args);
    return await handle();
  }
}
