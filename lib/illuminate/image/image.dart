/// Illuminate\Image ported to Dart (basic image header inspection & dimension helpers).
library;

import 'dart:io';
import 'dart:typed_data';

class ImageDimensions {
  final int width;
  final int height;
  final String format;

  const ImageDimensions({
    required this.width,
    required this.height,
    required this.format,
  });
}

/// Lightweight image inspector (`Illuminate\Image` equivalent).
class ImageManager {
  const ImageManager();

  ImageDimensions? inspectFile(String path) {
    final file = File(path);
    if (!file.existsSync()) return null;
    return inspectBytes(file.readAsBytesSync());
  }

  ImageDimensions? inspectBytes(Uint8List bytes) {
    // PNG signature: 89 50 4E 47 0D 0A 1A 0A, IHDR width/height at offsets 16..23
    if (bytes.length >= 24 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      final bd = ByteData.sublistView(bytes);
      return ImageDimensions(
        width: bd.getUint32(16, Endian.big),
        height: bd.getUint32(20, Endian.big),
        format: 'png',
      );
    }

    // GIF87a / GIF89a
    if (bytes.length >= 10 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46) {
      final bd = ByteData.sublistView(bytes);
      return ImageDimensions(
        width: bd.getUint16(6, Endian.little),
        height: bd.getUint16(8, Endian.little),
        format: 'gif',
      );
    }
    return null;
  }
}
