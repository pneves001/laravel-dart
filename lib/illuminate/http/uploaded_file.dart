part of 'http.dart';

/// Represents an uploaded file on an HTTP Request.
class UploadedFile {
  final String originalName;
  final String mimeType;
  final List<int> bytes;

  const UploadedFile({
    required this.originalName,
    required this.bytes,
    this.mimeType = 'application/octet-stream',
  });

  int get size => bytes.length;

  String get clientOriginalExtension {
    final idx = originalName.lastIndexOf('.');
    return idx == -1 ? '' : originalName.substring(idx + 1);
  }
}
