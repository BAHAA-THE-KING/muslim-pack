import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Access to the public shared-storage root plus the Android permission that
/// allows writing the fixed `Muslim Pack/backups` folder.
class StorageAccessService {
  const StorageAccessService();

  static const MethodChannel _channel = MethodChannel(
    'com.muslimpack.muslim_pack/storage',
  );

  Future<int> sdkInt() async {
    try {
      final version = await _channel.invokeMethod<int>('getSdkInt');
      if (version != null) return version;
    } catch (_) {
      // Fall through to a conservative default on non-Android/test hosts.
    }
    return 0;
  }

  Future<String> publicRootPath() async {
    try {
      final path = await _channel.invokeMethod<String>('getPublicRootPath');
      if (path != null && path.isNotEmpty) return path;
    } catch (_) {
      // Fall back to the standard Android emulated-storage root.
    }
    return '/storage/emulated/0';
  }

  Future<bool> isGranted() async {
    try {
      final permission = await _permission();
      final status = await permission.status;
      return status.isGranted || status.isLimited;
    } catch (_) {
      return false;
    }
  }

  Future<bool> request() async {
    try {
      final permission = await _permission();
      final status = await permission.request();
      return status.isGranted || status.isLimited;
    } catch (_) {
      return false;
    }
  }

  Future<Permission> _permission() async {
    final sdk = await sdkInt();
    return sdk >= 30 ? Permission.manageExternalStorage : Permission.storage;
  }
}
