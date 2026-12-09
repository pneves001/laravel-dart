part of 'filesystem.dart';

/// Local disk implementation scoped to a root directory.
class LocalFilesystemDisk implements FilesystemDisk {
  final String root;
  final Filesystem _fs;

  LocalFilesystemDisk(this.root, [Filesystem? fs]) : _fs = fs ?? Filesystem();

  @override
  String path(String filePath) {
    final clean = filePath.startsWith('/') ? filePath.substring(1) : filePath;
    final canonicalRoot = p.canonicalize(root);
    final resolved = p.canonicalize(p.join(canonicalRoot, clean));
    if (resolved != canonicalRoot && !p.isWithin(canonicalRoot, resolved)) {
      throw ArgumentError('Path traversal detected for [$filePath].');
    }
    return resolved;
  }

  @override
  bool exists(String filePath) => _fs.exists(path(filePath));

  @override
  String? get(String filePath) {
    final full = path(filePath);
    return _fs.isFile(full) ? _fs.get(full) : null;
  }

  @override
  bool put(String filePath, String contents) {
    _fs.put(path(filePath), contents);
    return true;
  }

  @override
  bool delete(String filePath) => _fs.delete(path(filePath));

  @override
  List<String> files([String directory = '']) {
    final target = directory.isEmpty ? root : path(directory);
    return _fs
        .files(target)
        .map((full) => p.relative(full, from: root))
        .toList();
  }
}
