part of 'filesystem.dart';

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
