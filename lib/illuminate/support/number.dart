part of 'support.dart';

/// Number formatting helpers matching `Illuminate\Support\Number`.
class Number {
  Number._();

  static String format(num number, {int? precision}) {
    if (precision != null) {
      return number.toStringAsFixed(precision);
    }
    return number.toString();
  }

  static String percentage(num number, {int precision = 0}) {
    return '${number.toStringAsFixed(precision)}%';
  }

  static String fileSize(int bytes, {int precision = 0}) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var size = bytes.toDouble();
    var unitIndex = 0;
    while (size >= 1024 && unitIndex < units.length - 1) {
      size /= 1024;
      unitIndex++;
    }
    return '${size.toStringAsFixed(unitIndex == 0 ? 0 : precision)} ${units[unitIndex]}';
  }
}
