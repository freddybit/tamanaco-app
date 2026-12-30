import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and broadcasts the user's preferred [ThemeMode] (Claro / Oscuro /
/// Sistema). Defaults to [ThemeMode.light] for optimal outdoor readability.
class ThemeController extends ChangeNotifier {
  ThemeController({this._prefs});

  static const String storageKey = 'tamanaco_theme_mode';

  SharedPreferences? _prefs;
  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<void> load() async {
    final prefs = await _getPrefs();
    final saved = prefs.getString(storageKey);
    final parsed = _fromStorageValue(saved);
    if (parsed != _themeMode) {
      _themeMode = parsed;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final prefs = await _getPrefs();
    await prefs.setString(storageKey, _toStorageValue(mode));
  }

  static ThemeMode _fromStorageValue(String? raw) {
    switch (raw) {
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      case 'light':
      default:
        return ThemeMode.light;
    }
  }

  static String _toStorageValue(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.light:
        return 'light';
    }
  }
}
