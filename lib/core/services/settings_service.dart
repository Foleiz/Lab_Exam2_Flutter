import 'package:shared_preferences/shared_preferences.dart';

/// บริการจัดการ Settings ของแอปโดยใช้ SharedPreferences
class SettingsService {
  static const _keyThemeMode = 'theme_mode'; // 0=system, 1=light, 2=dark

  final SharedPreferences _prefs;

  SettingsService(this._prefs);

  /// อ่านค่า ThemeMode ที่บันทึกไว้ (default = 0 = system)
  int getThemeMode() => _prefs.getInt(_keyThemeMode) ?? 0;

  /// บันทึก ThemeMode ลง SharedPreferences
  Future<void> setThemeMode(int mode) async {
    await _prefs.setInt(_keyThemeMode, mode);
  }
}
