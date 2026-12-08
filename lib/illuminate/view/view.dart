/// Illuminate\View ported to Dart (ViewFactory, View, BladeCompiler).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../contracts/contracts.dart';
import '../support/support.dart';

/// Resolves view files from disk (`Illuminate\View\FileViewFinder`).
class ViewFinder {
  final List<String> paths;
  final List<String> extensions;

  ViewFinder(this.paths, {this.extensions = const ['.blade.html', '.blade.php', '.html']});

  String find(String name) {
    if (name.contains('..') || name.contains('/') || name.contains('\\')) {
      throw ArgumentError('Invalid view name [$name].');
    }
    final rel = name.replaceAll('.', '/');
    for (final base in paths) {
      final canonicalBase = p.canonicalize(base);
      for (final ext in extensions) {
        final candidate = p.canonicalize(p.join(canonicalBase, '$rel$ext'));
        if (!p.isWithin(canonicalBase, candidate)) {
          throw ArgumentError('Path traversal detected for view [$name].');
        }
        if (File(candidate).existsSync()) {
          return candidate;
        }
      }
    }
    throw ArgumentError('View [$name] not found in paths: $paths');
  }

  bool exists(String name) {
    try {
      find(name);
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Blade template compiler & runtime evaluator for Dart.
class BladeCompiler {
  final ViewFactory? factory;

  BladeCompiler([this.factory]);

  /// Render a Blade template string with the given [data] context.
  String renderString(String template, [Map<String, dynamic> data = const {}]) {
    var source = _stripComments(template);

    // Handle @extends + @section + @yield layout inheritance
    final extendsMatch =
        RegExp(r'''@extends\(\s*['"]([^'"]+)['"]\s*\)''').firstMatch(source);
    if (extendsMatch != null && factory != null) {
      final layoutName = extendsMatch.group(1)!;
      final sections = _extractSections(source);
      var layoutTemplate = factory!.readRaw(layoutName);
      layoutTemplate = layoutTemplate.replaceAllMapped(
          RegExp(r'''@yield\(\s*['"]([^'"]+)['"](?:\s*,\s*['"]([^'"]*)['"])?\s*\)'''),
          (m) {
        final name = m.group(1)!;
        final fallback = m.group(2) ?? '';
        return sections[name] ?? fallback;
      });
      source = layoutTemplate;
    }

    // Handle @include('partial', ...)
    source = source.replaceAllMapped(
        RegExp(r'''@include\(\s*['"]([^'"]+)['"]\s*\)'''), (m) {
      if (factory == null) return '';
      return renderString(factory!.readRaw(m.group(1)!), data);
    });

    // Handle @fonts directive (Laravel 13 welcome view)
    source = source.replaceAll(
        '@fonts',
        '<link rel="preconnect" href="https://fonts.bunny.net">\n'
        '        <link href="https://fonts.bunny.net/css?family=instrument-sans:400,500,600" rel="stylesheet" />');

    // Handle @csrf and @method
    final csrfToken = data['_token']?.toString() ?? '';
    source = source.replaceAll(
        '@csrf', '<input type="hidden" name="_token" value="${_escapeHtml(csrfToken)}">');
    source = source.replaceAllMapped(
        RegExp(r'''@method\(\s*['"]([^'"]+)['"]\s*\)'''),
        (m) => '<input type="hidden" name="_method" value="${_escapeHtml(m.group(1)!)}">');

    // Handle @vite(...)
    source = source.replaceAllMapped(RegExp(r'@vite\([^\)]*\)'), (_) => '');

    // Evaluate control structures (@if, @unless, @auth, @guest, @foreach)
    source = _evaluateBlocks(source, data);

    // Evaluate unescaped {!! expr !!}
    source = source.replaceAllMapped(RegExp(r'\{!!\s*(.+?)\s*!!\}', dotAll: true), (m) {
      final val = _evaluateExpr(m.group(1)!, data);
      return val?.toString() ?? '';
    });

    // Evaluate escaped {{ expr }}
    source = source.replaceAllMapped(RegExp(r'\{\{\s*(.+?)\s*\}\}', dotAll: true), (m) {
      final val = _evaluateExpr(m.group(1)!, data);
      return _escapeHtml(val?.toString() ?? '');
    });

    return source;
  }

  String _stripComments(String src) =>
      src.replaceAll(RegExp(r'\{\{--.*?--\}\}', dotAll: true), '');

  Map<String, String> _extractSections(String src) {
    final sections = <String, String>{};
    final blockRe = RegExp(
        r'''@section\(\s*['"]([^'"]+)['"]\s*\)(.*?)@endsection''',
        dotAll: true);
    for (final m in blockRe.allMatches(src)) {
      sections[m.group(1)!] = m.group(2)!.trim();
    }
    final inlineRe = RegExp(
        r'''@section\(\s*['"]([^'"]+)['"]\s*,\s*['"]([^'"]*)['"]\s*\)''');
    for (final m in inlineRe.allMatches(src)) {
      sections[m.group(1)!] = m.group(2)!;
    }
    return sections;
  }

  String _evaluateBlocks(String src, Map<String, dynamic> data) {
    var out = src;

    // @foreach ($items as $item) ... @endforeach
    final foreachRe = RegExp(
        r'@foreach\s*\(\s*\$?([a-zA-Z0-9_.]+)\s+as\s+\$?([a-zA-Z0-9_]+)\s*\)(.*?)@endforeach',
        dotAll: true);
    while (foreachRe.hasMatch(out)) {
      out = out.replaceFirstMapped(foreachRe, (m) {
        final listExpr = m.group(1)!;
        final itemVar = m.group(2)!;
        final body = m.group(3)!;
        final collection = _resolveVar(listExpr, data);
        if (collection is! Iterable) return '';
        final buf = StringBuffer();
        for (final item in collection) {
          final scoped = {...data, itemVar: item};
          buf.write(renderString(body, scoped));
        }
        return buf.toString();
      });
    }

    // @auth ... @else ... @endauth  or @auth ... @endauth
    out = _evalDirectivePair(out, 'auth', (_) => data['auth'] == true || data['user'] != null);
    out = _evalDirectivePair(out, 'guest', (_) => data['auth'] != true && data['user'] == null);

    // @unless (cond) ... @endunless
    out = _evalConditional(out, 'unless', data, negate: true);

    // @if (cond) ... @elseif ... @else ... @endif
    out = _evalIfBlocks(out, data);

    return out;
  }

  String _evalDirectivePair(String src, String name, bool Function(String?) predicate) {
    final re = RegExp('@$name\\b(.*?)@end$name', dotAll: true);
    while (re.hasMatch(src)) {
      src = src.replaceFirstMapped(re, (m) {
        final inner = m.group(1)!;
        final parts = inner.split('@else');
        final truthy = predicate(null);
        if (truthy) return parts.first;
        return parts.length > 1 ? parts[1] : '';
      });
    }
    return src;
  }

  String _evalConditional(String src, String name, Map<String, dynamic> data,
      {bool negate = false}) {
    final re = RegExp('@$name\\s*\\(([^\\)]+)\\)(.*?)@end$name', dotAll: true);
    while (re.hasMatch(src)) {
      src = src.replaceFirstMapped(re, (m) {
        final cond = _evaluateCondition(m.group(1)!, data);
        final pass = negate ? !cond : cond;
        final parts = m.group(2)!.split('@else');
        if (pass) return parts.first;
        return parts.length > 1 ? parts[1] : '';
      });
    }
    return src;
  }

  String _evalIfBlocks(String src, Map<String, dynamic> data) {
    // Handles innermost @if(...) ... @endif blocks first so nested @if works cleanly
    final tokenRe = RegExp(r'@if\s*\(|@endif\b');
    while (true) {
      final matches = tokenRe.allMatches(src).toList();
      if (matches.isEmpty) break;

      var openIdx = -1;
      var closeStart = -1;
      var closeEnd = -1;
      for (final m in matches) {
        final text = m.group(0)!;
        if (text.startsWith('@if')) {
          openIdx = m.start;
        } else if (openIdx != -1) {
          closeStart = m.start;
          closeEnd = m.end;
          break;
        }
      }
      if (openIdx == -1 || closeStart == -1) break;

      // Extract balanced condition inside @if(...)
      final parenStart = src.indexOf('(', openIdx);
      final parenEnd = _findMatchingParen(src, parenStart);
      if (parenEnd == -1) break;

      final condStr = src.substring(parenStart + 1, parenEnd);
      final innerBody = src.substring(parenEnd + 1, closeStart);
      final rendered = _evaluateIfBody(condStr, innerBody, data);

      src = src.substring(0, openIdx) + rendered + src.substring(closeEnd);
    }
    return src;
  }

  int _findMatchingParen(String s, int openPos) {
    var depth = 0;
    for (var i = openPos; i < s.length; i++) {
      if (s[i] == '(') depth++;
      if (s[i] == ')') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }

  String _evaluateIfBody(String firstCond, String body, Map<String, dynamic> data) {
    // Split top-level @elseif(...) and @else
    final branches = <({String? cond, String body})>[];
    final branchRe = RegExp(r'@elseif\s*\(([^\n]+?)\)|@else\b');
    var cursor = 0;
    String? currentCond = firstCond;

    for (final m in branchRe.allMatches(body)) {
      branches.add((cond: currentCond, body: body.substring(cursor, m.start)));
      currentCond = m.group(1); // null for @else
      cursor = m.end;
    }
    branches.add((cond: currentCond, body: body.substring(cursor)));

    for (final b in branches) {
      if (b.cond == null || _evaluateCondition(b.cond!, data)) {
        return b.body;
      }
    }
    return '';
  }

  bool _evaluateCondition(String expr, Map<String, dynamic> data) {
    final trimmed = expr.trim();
    if (trimmed.contains('||')) {
      return trimmed.split('||').any((p) => _evaluateCondition(p, data));
    }
    if (trimmed.contains('&&')) {
      return trimmed.split('&&').every((p) => _evaluateCondition(p, data));
    }
    if (trimmed.startsWith('!')) {
      return !_evaluateCondition(trimmed.substring(1), data);
    }

    // Route::has('...')
    final routeHas =
        RegExp(r'''^Route::has\(\s*['"]([^'"]+)['"]\s*\)$''').firstMatch(trimmed);
    if (routeHas != null) {
      return factory?.hasNamedRoute?.call(routeHas.group(1)!) ?? false;
    }

    // file_exists(public_path('...'))
    final fileExists = RegExp(r'''^file_exists\((.+)\)$''').firstMatch(trimmed);
    if (fileExists != null) {
      final pathVal = _evaluateExpr(fileExists.group(1)!, data)?.toString() ?? '';
      return pathVal.isNotEmpty && File(pathVal).existsSync();
    }

    // Equality / inequality
    if (trimmed.contains('===')) {
      final parts = trimmed.split('===');
      return _evaluateExpr(parts[0], data) == _evaluateExpr(parts[1], data);
    }
    if (trimmed.contains('==')) {
      final parts = trimmed.split('==');
      return _evaluateExpr(parts[0], data)?.toString() ==
          _evaluateExpr(parts[1], data)?.toString();
    }
    if (trimmed.contains('!=')) {
      final parts = trimmed.split('!=');
      return _evaluateExpr(parts[0], data)?.toString() !=
          _evaluateExpr(parts[1], data)?.toString();
    }

    final val = _evaluateExpr(trimmed, data);
    if (val == null) return false;
    if (val is bool) return val;
    if (val is num) return val != 0;
    if (val is String) return val.isNotEmpty && val != '0';
    if (val is Iterable) return val.isNotEmpty;
    if (val is Map) return val.isNotEmpty;
    return true;
  }

  dynamic _evaluateExpr(String rawExpr, Map<String, dynamic> data) {
    final expr = rawExpr.trim();
    if ((expr.startsWith("'") && expr.endsWith("'")) ||
        (expr.startsWith('"') && expr.endsWith('"'))) {
      return expr.substring(1, expr.length - 1);
    }
    if (expr == 'true') return true;
    if (expr == 'false') return false;
    if (expr == 'null') return null;
    final numVal = num.tryParse(expr);
    if (numVal != null) return numVal;

    // config('key', 'default')
    final cfgMatch = RegExp(
            r'''^config\(\s*['"]([^'"]+)['"]\s*(?:,\s*['"]([^'"]*)['"]\s*)?\)$''')
        .firstMatch(expr);
    if (cfgMatch != null) {
      return factory?.configLookup?.call(cfgMatch.group(1)!) ?? cfgMatch.group(2);
    }

    // route('name')
    final routeMatch =
        RegExp(r'''^route\(\s*['"]([^'"]+)['"]\s*\)$''').firstMatch(expr);
    if (routeMatch != null) {
      return factory?.routeLookup?.call(routeMatch.group(1)!) ?? '#';
    }

    // url('path')
    final urlMatch =
        RegExp(r'''^url\(\s*['"]([^'"]+)['"]\s*\)$''').firstMatch(expr);
    if (urlMatch != null) {
      return factory?.urlLookup?.call(urlMatch.group(1)!) ?? urlMatch.group(1)!;
    }

    // public_path('...')
    final publicMatch =
        RegExp(r'''^public_path\(\s*['"]([^'"]*)['"]\s*\)$''').firstMatch(expr);
    if (publicMatch != null) {
      return factory?.publicPathLookup?.call(publicMatch.group(1)!) ?? '';
    }

    // app()->version()
    if (expr == 'app()->version()') {
      return factory?.versionLookup?.call() ?? '13.17.0-dart';
    }

    // str_replace('_', '-', app()->getLocale()) or app()->getLocale()
    if (expr.contains('app()->getLocale()')) {
      final loc = factory?.localeLookup?.call() ?? 'en';
      if (expr.startsWith('str_replace')) {
        return loc.replaceAll('_', '-');
      }
      return loc;
    }

    // $variable or variable.nested
    return _resolveVar(expr, data);
  }

  dynamic _resolveVar(String expr, Map<String, dynamic> data) {
    final clean = expr.startsWith(r'$') ? expr.substring(1) : expr;
    return Arr.get(data, clean);
  }

  static String _escapeHtml(String input) => const HtmlEscape().convert(input);
}

/// View instance (`Illuminate\View\View`).
class View implements Renderable {
  final ViewFactory factory;
  final String viewName;
  final String path;
  final Map<String, dynamic> data;

  View(this.factory, this.viewName, this.path, [Map<String, dynamic>? data])
      : data = Map<String, dynamic>.from(data ?? const {});

  View withData(String key, dynamic value) {
    data[key] = value;
    return this;
  }

  @override
  FutureOr<String> render() {
    final template = File(path).readAsStringSync();
    final merged = {...factory.sharedData, ...data};
    return factory.compiler.renderString(template, merged);
  }
}

/// View Factory (`Illuminate\View\Factory`).
class ViewFactory {
  final ViewFinder finder;
  late final BladeCompiler compiler;
  final Map<String, dynamic> sharedData = {};

  bool Function(String name)? hasNamedRoute;
  dynamic Function(String key)? configLookup;
  String Function(String name)? routeLookup;
  String Function(String path)? urlLookup;
  String Function(String path)? publicPathLookup;
  String Function()? localeLookup;
  String Function()? versionLookup;

  ViewFactory(
    this.finder, {
    this.hasNamedRoute,
    this.configLookup,
    this.routeLookup,
    this.urlLookup,
    this.publicPathLookup,
    this.localeLookup,
    this.versionLookup,
  }) {
    compiler = BladeCompiler(this);
  }

  void share(String key, dynamic value) => sharedData[key] = value;

  bool exists(String name) => finder.exists(name);

  String readRaw(String name) => File(finder.find(name)).readAsStringSync();

  View make(String name, [Map<String, dynamic> data = const {}]) {
    final path = finder.find(name);
    return View(this, name, path, data);
  }

  String render(String name, [Map<String, dynamic> data = const {}]) {
    return make(name, data).render() as String;
  }
}
