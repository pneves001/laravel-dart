part of 'session.dart';

/// File-backed session handler (`file` driver).
class FileSessionHandler implements SessionHandlerContract {
  final String directory;
  static final RegExp _validId = RegExp(r'^[A-Za-z0-9]{40}$');

  FileSessionHandler(this.directory);

  String _sessionPath(String sessionId) {
    if (!_validId.hasMatch(sessionId)) {
      throw ArgumentError('Invalid session ID.');
    }
    return p.join(directory, sessionId);
  }

  @override
  bool open(String savePath, String name) => true;

  @override
  bool close() => true;

  @override
  String read(String sessionId) {
    if (!_validId.hasMatch(sessionId)) return '';
    final file = File(_sessionPath(sessionId));
    if (!file.existsSync()) return '';
    return file.readAsStringSync();
  }

  @override
  bool write(String sessionId, String data) {
    final file = File(_sessionPath(sessionId));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(data);
    return true;
  }

  @override
  bool destroy(String sessionId) {
    if (!_validId.hasMatch(sessionId)) return false;
    final file = File(_sessionPath(sessionId));
    if (file.existsSync()) file.deleteSync();
    return true;
  }

  @override
  int gc(int maxLifetime) {
    final dir = Directory(directory);
    if (!dir.existsSync()) return 0;
    final cutoff = DateTime.now().subtract(Duration(seconds: maxLifetime));
    var deleted = 0;
    for (final entity in dir.listSync().whereType<File>()) {
      if (entity.lastModifiedSync().isBefore(cutoff)) {
        entity.deleteSync();
        deleted++;
      }
    }
    return deleted;
  }
}
