part of 'console.dart';

/// Scheduled task entry (`Illuminate\Console\Scheduling\Event`).
class ScheduledEvent {
  final FutureOr<void> Function() task;
  String expression = '* * * * *';
  String? descriptionText;

  ScheduledEvent(this.task);

  ScheduledEvent everyMinute() {
    expression = '* * * * *';
    return this;
  }

  ScheduledEvent hourly() {
    expression = '0 * * * *';
    return this;
  }

  ScheduledEvent daily() {
    expression = '0 0 * * *';
    return this;
  }

  ScheduledEvent cron(String expr) {
    expression = expr;
    return this;
  }

  ScheduledEvent name(String text) {
    descriptionText = text;
    return this;
  }
}

/// Task Scheduler (`Illuminate\Console\Scheduling\Schedule`).
class Schedule {
  final List<ScheduledEvent> events = [];

  ScheduledEvent call(FutureOr<void> Function() callback) {
    final evt = ScheduledEvent(callback);
    events.add(evt);
    return evt;
  }

  ScheduledEvent command(String commandName, ConsoleApplication artisan) {
    return call(() => artisan.call(commandName));
  }
}
