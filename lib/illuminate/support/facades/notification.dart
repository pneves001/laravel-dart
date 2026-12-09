import '../../notifications/notifications.dart';
import 'helpers.dart';

class NotificationFacade {
  NotificationFacade._();
  static Future<void> send(Object notifiable, Notification notification) =>
      app().notifications.send(notifiable, notification);
  static void fake() => app().notifications.fake();
}
