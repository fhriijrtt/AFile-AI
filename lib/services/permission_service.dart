import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

/// Menangani izin penyimpanan:
/// Android 11+ -> MANAGE_EXTERNAL_STORAGE (All files access)
/// Android 10 ke bawah -> READ/WRITE_EXTERNAL_STORAGE
class PermissionService {
  static Future<bool> hasAccess() async {
    if (!Platform.isAndroid) return true;
    if (await Permission.manageExternalStorage.isGranted) return true;
    return Permission.storage.isGranted;
  }

  static Future<bool> request() async {
    if (!Platform.isAndroid) return true;
    final manage = await Permission.manageExternalStorage.request();
    if (manage.isGranted) return true;
    final storage = await Permission.storage.request();
    return storage.isGranted;
  }

  static Future<void> openSettings() async {
    await openAppSettings();
  }
}
