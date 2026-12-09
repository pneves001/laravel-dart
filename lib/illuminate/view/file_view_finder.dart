part of 'view.dart';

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
