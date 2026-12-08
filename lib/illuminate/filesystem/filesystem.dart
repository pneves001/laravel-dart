/// Illuminate\Filesystem ported to Dart.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Local file system utility matching `Illuminate\Filesystem\Filesystem`.
class Filesystem {
  bool exists(String path) =>
      File(path).existsSync() || Directory(path).existsSync();

  bool missing(String path) => !exists(path);

  bool isFile(String path) => File(path).existsSync();

  bool isDirectory(String path) => Directory(path).existsSync();

  String get(String path) => File(path).readAsStringSync();

  Uint8List getBytes(String path) => File(path).readAsBytesSync();

  void put(String path, String contents) {
    ensureDirectoryExists(p.dirname(path));
    File(path).writeAsStringSync(contents);
  }

  void putBytes(String path, List<int> bytes) {
    ensureDirectoryExists(p.dirname(path));
    File(path).writeAsBytesSync(bytes);
  }

  void append(String path, String data) {
    ensureDirectoryExists(p.dirname(path));
    File(path).writeAsStringSync(data, mode: FileMode.append);
  }

  void prepend(String path, String data) {
    final current = exists(path) ? get(path) : '';
    put(path, '$data$current');
  }

  bool delete(Object paths) {
    final list = paths is Iterable ? paths.cast<String>() : [paths as String];
    var success = true;
    for (final path in list) {
      final file = File(path);
      if (file.existsSync()) {
        file.deleteSync();
      } else {
        success = false;
      }
    }
    return success;
  }

  void copy(String path, String target) {
    ensureDirectoryExists(p.dirname(target));
    File(path).copySync(target);
  }

  void move(String path, String target) {
    ensureDirectoryExists(p.dirname(target));
    File(path).renameSync(target);
  }

  int size(String path) => File(path).lengthSync();

  DateTime lastModified(String path) => File(path).lastModifiedSync();

  String extension(String path) => p.extension(path).replaceFirst('.', '');

  String basename(String path) => p.basename(path);

  String dirname(String path) => p.dirname(path);

  void ensureDirectoryExists(String path, {bool recursive = true}) {
    final dir = Directory(path);
    if (!dir.existsSync()) {
      dir.createSync(recursive: recursive);
    }
  }

  void makeDirectory(String path, {bool recursive = true}) =>
      ensureDirectoryExists(path, recursive: recursive);

  void deleteDirectory(String directory, {bool preserve = false}) {
    final dir = Directory(directory);
    if (!dir.existsSync()) return;
    if (preserve) {
      for (final entity in dir.listSync()) {
        entity.deleteSync(recursive: true);
      }
    } else {
      dir.deleteSync(recursive: true);
    }
  }

  List<String> files(String directory, {bool recursive = false}) {
    final dir = Directory(directory);
    if (!dir.existsSync()) return [];
    return dir
        .listSync(recursive: recursive)
        .whereType<File>()
        .map((f) => f.path)
        .toList()
      ..sort();
  }

  List<String> directories(String directory) {
    final dir = Directory(directory);
    if (!dir.existsSync()) return [];
    return dir
        .listSync(recursive: false)
        .whereType<Directory>()
        .map((d) => d.path)
        .toList()
      ..sort();
  }
}

/// Abstract Storage disk contract matching `Illuminate\Contracts\Filesystem\Filesystem`.
abstract class FilesystemDisk {
  bool exists(String path);
  String? get(String path);
  bool put(String path, String contents);
  bool delete(String path);
  List<String> files([String directory = '']);
  String path(String filePath);
}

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

/// Storage manager matching `Illuminate\Filesystem\FilesystemManager`.
class FilesystemManager {
  final Map<String, FilesystemDisk> _disks = {};
  String _defaultDisk;

  FilesystemManager({
    String defaultDisk = 'local',
    Map<String, FilesystemDisk>? disks,
  }) : _defaultDisk = defaultDisk {
    if (disks != null) _disks.addAll(disks);
  }

  void addDisk(String name, FilesystemDisk disk) => _disks[name] = disk;

  void setDefaultDisk(String name) => _defaultDisk = name;

  FilesystemDisk disk([String? name]) {
    final key = name ?? _defaultDisk;
    final resolved = _disks[key];
    if (resolved == null) {
      throw StateError('Disk [$key] is not configured.');
    }
    return resolved;
  }

  FilesystemDisk fake([String disk = 'local']) {
    final mem = MemoryFilesystemDisk();
    _disks[disk] = mem;
    return mem;
  }
}
