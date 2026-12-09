part of 'foundation.dart';

/// Maintenance mode state checker (`Illuminate\Foundation\MaintenanceMode`).
class MaintenanceMode {
  final String downFilePath;

  const MaintenanceMode(this.downFilePath);

  bool active() => File(downFilePath).existsSync();
}
