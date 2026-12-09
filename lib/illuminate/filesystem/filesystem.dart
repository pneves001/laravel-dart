/// Illuminate\Filesystem ported to Dart.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

part 'local_filesystem.dart';
part 'local_disk.dart';
part 'memory_disk.dart';
part 'filesystem_manager.dart';

/// Abstract Storage disk contract matching `Illuminate\Contracts\Filesystem\Filesystem`.
abstract class FilesystemDisk {
  bool exists(String path);
  String? get(String path);
  bool put(String path, String contents);
  bool delete(String path);
  List<String> files([String directory = '']);
  String path(String filePath);
}
