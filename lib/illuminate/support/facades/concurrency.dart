import 'helpers.dart';

class Concurrency {
  Concurrency._();
  static Future<List<T>> run<T>(List<Future<T> Function()> tasks, [String? driver]) =>
      app().concurrency.run<T>(tasks, driver);
}
