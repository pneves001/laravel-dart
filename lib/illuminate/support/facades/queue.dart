import 'helpers.dart';

class Queue {
  Queue._();
  static Future<int?> push(String jobName, [Map<String, dynamic> data = const {}, String? queue]) =>
      app().queue.push(jobName, data, queue);
  static void fake() => app().queue.fake();
}
