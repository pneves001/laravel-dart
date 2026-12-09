import '../../redis/redis.dart';
import 'helpers.dart';

class Redis {
  Redis._();
  static RedisConnection connection([String name = 'default']) =>
      app().redis.connection(name);
}
