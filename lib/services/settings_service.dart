import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Menyimpan API key Gemini milik user di penyimpanan aman perangkat
/// (Android Keystore). Tidak ada key yang ditanam di kode maupun build.
class SettingsService {
  static const _keyName = 'gemini_api_key';
  static const _storage = FlutterSecureStorage();

  static Future<String?> getApiKey() async {
    try {
      final v = await _storage.read(key: _keyName);
      if (v == null || v.trim().isEmpty) return null;
      return v.trim();
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveApiKey(String key) async {
    await _storage.write(key: _keyName, value: key.trim());
  }

  static Future<void> clearApiKey() async {
    await _storage.delete(key: _keyName);
  }
}
