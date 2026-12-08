/// Illuminate\Notifications ported to Dart.
library;

import 'dart:async';

import '../mail/mail.dart';

/// Base Notification (`Illuminate\Notifications\Notification`).
abstract class Notification {
  List<String> via(Object notifiable);
  Mailable? toMail(Object notifiable) => null;
  Map<String, dynamic> toArray(Object notifiable) => const {};
}

/// Mixin for models that can receive notifications (`Notifiable`).
mixin Notifiable {
  final List<Map<String, dynamic>> databaseNotifications = [];

  Future<void> notify(Notification notification, ChannelManager manager) async {
    await manager.send(this, notification);
  }
}

/// Anonymous notifiable for on-demand notifications (`Notification::route(...)`).
class AnonymousNotifiable {
  final Map<String, dynamic> routes = {};

  AnonymousNotifiable route(String channel, dynamic address) {
    routes[channel] = address;
    return this;
  }
}

/// Notification Channel Manager (`Illuminate\Notifications\ChannelManager`).
class ChannelManager {
  final MailManager? mailManager;
  final List<({Object notifiable, Notification notification})> sentFake = [];
  bool _faking = false;

  ChannelManager({this.mailManager});

  void fake() {
    _faking = true;
    sentFake.clear();
  }

  Future<void> send(Object notifiable, Notification notification) async {
    if (_faking) {
      sentFake.add((notifiable: notifiable, notification: notification));
      return;
    }

    final channels = notification.via(notifiable);
    for (final channel in channels) {
      if (channel == 'database' && notifiable is Notifiable) {
        notifiable.databaseNotifications.add(notification.toArray(notifiable));
      } else if (channel == 'mail' && mailManager != null) {
        final mailable = notification.toMail(notifiable);
        if (mailable != null) {
          final target = notifiable is AnonymousNotifiable
              ? notifiable.routes['mail']?.toString()
              : null;
          if (target != null) {
            await mailManager!.to(target).send(mailable);
          }
        }
      }
    }
  }

  void assertSentTo(Object notifiable, Type notificationType) {
    final matched = sentFake.any((item) =>
        identical(item.notifiable, notifiable) &&
        item.notification.runtimeType == notificationType);
    if (!matched) {
      throw StateError(
          'The expected [$notificationType] notification was not sent.');
    }
  }
}
