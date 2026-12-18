import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import 'storage_access_service.dart';

/// Snapshot of the Android permissions that keep prayer reminders reliable.
@immutable
class PermissionHealth {
  const PermissionHealth({
    required this.notifications,
    required this.exactAlarms,
    required this.fullScreenIntent,
    required this.batteryUnrestricted,
    required this.location,
    required this.storage,
  });

  final bool notifications;
  final bool exactAlarms;
  final bool fullScreenIntent;
  final bool batteryUnrestricted;
  final bool location;
  final bool storage;

  bool get allCriticalGranted =>
      notifications && exactAlarms && batteryUnrestricted;

  static const unknown = PermissionHealth(
    notifications: false,
    exactAlarms: false,
    fullScreenIntent: false,
    batteryUnrestricted: false,
    location: false,
    storage: false,
  );
}

class PermissionHealthService {
  const PermissionHealthService();

  Future<PermissionHealth> check() async {
    final notification = await _isGranted(Permission.notification);
    final exact = await _isGranted(Permission.scheduleExactAlarm);
    final battery = await _isGranted(
      Permission.ignoreBatteryOptimizations,
    );
    var location = false;
    try {
      final permission = await Geolocator.checkPermission();
      location =
          permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (_) {
      location = false;
    }
    final storage = await const StorageAccessService().isGranted();

    return PermissionHealth(
      notifications: notification,
      exactAlarms: exact,
      // Android does not expose a runtime check for USE_FULL_SCREEN_INTENT;
      // the app declares it and the OS prompts on Android 14+. Treat it as
      // available whenever notifications are granted.
      fullScreenIntent: notification,
      batteryUnrestricted: battery,
      location: location,
      storage: storage,
    );
  }

  Future<bool> _isGranted(Permission permission) async {
    try {
      final status = await permission.status;
      return status.isGranted || status.isLimited;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestNotifications() async {
    final status = await Permission.notification.request();
    return status.isGranted;
  }

  Future<bool> requestExactAlarms() async {
    final status = await Permission.scheduleExactAlarm.request();
    return status.isGranted;
  }

  Future<bool> requestBatteryUnrestricted() async {
    final status = await Permission.ignoreBatteryOptimizations.request();
    return status.isGranted;
  }

  Future<bool> requestLocation() async {
    final status = await Permission.locationWhenInUse.request();
    return status.isGranted;
  }

  Future<bool> requestStorage() => const StorageAccessService().request();

  Future<void> openAppSettingsPage() => openAppSettings();

  /// Requests every permission that matters for background reminders.
  /// Location is intentionally excluded: it is only requested on demand when
  /// the user taps GPS auto-detect (see [currentPosition]).
  Future<PermissionHealth> requestAll() async {
    await requestNotifications();
    await requestExactAlarms();
    await requestBatteryUnrestricted();
    return check();
  }

  Future<Position?> currentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (_) {
      return null;
    }
  }
}
