part of 'telescope.dart';

/// Telescope entry type constants (`Laravel\Telescope\EntryType`).
class TelescopeEntryType {
  TelescopeEntryType._();
  static const String request = 'request';
  static const String query = 'query';
  static const String exception = 'exception';
  static const String log = 'log';
  static const String event = 'event';
  static const String job = 'job';
  static const String mail = 'mail';
  static const String cache = 'cache';
  static const String command = 'command';
}
