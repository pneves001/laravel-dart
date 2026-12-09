part of 'filesystem.dart';

/// In-memory disk for `Storage::fake()`.
class MemoryFilesystemDisk implements FilesystemDisk {
  final Map<String, String> _files = {};

  @override
  String path(String filePath) => '/memory/$filePath';

  @override
  bool exists(String filePath) => _files.containsKey(filePath);

  @override
  String? get(String filePath) => _files[filePath];

  @override
  bool put(String filePath, String contents) {
    _files[filePath] = contents;
    return true;
  }

  @override
  bool delete(String filePath) => _files.remove(filePath) != null;

  @override
  List<String> files([String directory = '']) {
    if (directory.isEmpty) return _files.keys.toList()..sort();
    return _files.keys.where((k) => k.startsWith(directory)).toList()..sort();
  }
}
