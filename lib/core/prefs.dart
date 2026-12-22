import 'package:shared_preferences/shared_preferences.dart';

/// Thin wrapper over SharedPreferences so the rest of the app never has to
/// await the instance or remember key names.
class Prefs {
  Prefs._(this._p);

  final SharedPreferences _p;

  static late Prefs instance;

  static Future<void> init() async {
    instance = Prefs._(await SharedPreferences.getInstance());

    // Move installs made from development builds onto the production API.
    // Custom production/LAN URLs are deliberately left untouched.
    final savedBaseUrl = instance.getString(kBaseUrl);
    if (savedBaseUrl != null) {
      const legacyLocalUrls = {
        'http://10.0.2.2:8081/schemeerp/api/v1':
            'https://thoobajewellerry.in/thooba/api/v1',
        'http://localhost:8081/schemeerp/api/v1':
            'https://thoobajewellerry.in/thooba/api/v1',
        'http://10.0.2.2:8080/schemeerp/api/v1':
            'https://thoobajewellerry.in/thooba/api/v1',
        'http://localhost:8080/schemeerp/api/v1':
            'https://thoobajewellerry.in/thooba/api/v1',
      };
      final migratedBaseUrl = legacyLocalUrls[savedBaseUrl];
      if (migratedBaseUrl != null) {
        await instance.setString(kBaseUrl, migratedBaseUrl);
      }
    }
  }

  // --- keys ---
  static const kBaseUrl = 'base_url';
  static const kToken = 'auth_token';
  static const kRole = 'auth_role'; // 'customer' | 'agent'
  static const kProfile = 'auth_profile';
  static const kSavedLogin = 'saved_login';

  String? getString(String key) => _p.getString(key);

  Future<void> setString(String key, String value) => _p.setString(key, value);

  Future<void> remove(String key) => _p.remove(key);

  bool getBool(String key, {bool fallback = false}) =>
      _p.getBool(key) ?? fallback;

  Future<void> setBool(String key, bool value) => _p.setBool(key, value);
}
