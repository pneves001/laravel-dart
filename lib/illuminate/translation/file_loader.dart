part of 'translation.dart';

/// JSON/file translation loader (`Illuminate\Translation\FileLoader`).
class FileLoader implements TranslationLoader {
  final String path;
  FileLoader(this.path);

  @override
  Map<String, dynamic> load(String locale, String group, [String? namespace]) {
    final file = File(p.join(path, locale, '$group.json'));
    if (!file.existsSync()) {
      final rootJson = File(p.join(path, '$locale.json'));
      if (group == '*' && rootJson.existsSync()) {
        return jsonDecode(rootJson.readAsStringSync()) as Map<String, dynamic>;
      }
      return {};
    }
    return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  }
}
