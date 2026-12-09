import '../../filesystem/filesystem.dart';
import 'helpers.dart';

class Storage {
  Storage._();
  static FilesystemDisk disk([String? name]) => app().storage.disk(name);
  static FilesystemDisk fake([String disk = 'local']) => app().storage.fake(disk);
}
