part of 'filesystem.dart';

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
