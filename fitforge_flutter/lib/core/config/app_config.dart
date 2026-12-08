import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the API lives. The default comes from `--dart-define=API_BASE_URL=...` at build time,
/// In debug builds it can be overridden on the login screen (useful for a local server during testing).
/// Release builds always use the build-time address, so the APK cannot be pointed somewhere else.
class AppConfig {
  AppConfig(this._prefs);

  final SharedPreferences _prefs;

  static const String buildTimeBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'https://fitforge-theta-azure.vercel.app');
  static const _baseUrlKey = 'api_base_url';
  static const _forceOfflineKey = 'force_offline';

  String get baseUrl => kReleaseMode ? buildTimeBaseUrl : (_prefs.getString(_baseUrlKey) ?? buildTimeBaseUrl);

  Future<void> setBaseUrl(String? url) async {
    final clean = url?.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean == null || clean.isEmpty || clean == buildTimeBaseUrl) {
      await _prefs.remove(_baseUrlKey);
    } else {
      await _prefs.setString(_baseUrlKey, clean);
    }
  }

  /// "Force offline" switch in Settings. Lets me demonstrate offline mode without airplane mode.
  bool get forceOffline => _prefs.getBool(_forceOfflineKey) ?? false;
  Future<void> setForceOffline(bool value) => _prefs.setBool(_forceOfflineKey, value);
}
