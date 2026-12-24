import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../storage/local_storage.dart';

/// 应用外观主题模式控制器（支持跟随系统 / 浅色 / 深色 + 触感反馈偏好）
class ThemeController extends ChangeNotifier {
  ThemeController._();

  static final ThemeController instance = ThemeController._();

  static const String _themePrefKey = 'seahorse_theme_mode_v1';
  static const String _hapticsPrefKey = 'seahorse_haptics_enabled_v1';

  ThemeMode _themeMode = ThemeMode.system;
  bool _hapticsEnabled = true;

  ThemeMode get themeMode => _themeMode;
  bool get hapticsEnabled => _hapticsEnabled;

  String get modeCode {
    switch (_themeMode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  String get modeLabel {
    switch (_themeMode) {
      case ThemeMode.light:
        return '浅色模式';
      case ThemeMode.dark:
        return '深色模式';
      case ThemeMode.system:
        return '跟随系统';
    }
  }

  Future<void> init() async {
    final savedTheme = LocalStorage.getString(_themePrefKey);
    _themeMode = _parseMode(savedTheme);
    _hapticsEnabled = LocalStorage.getBool(_hapticsPrefKey) ?? true;
    notifyListeners();
  }

  static ThemeMode _parseMode(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    await LocalStorage.setString(_themePrefKey, modeCode);
    notifyListeners();
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    if (_hapticsEnabled == enabled) return;
    _hapticsEnabled = enabled;
    await LocalStorage.setBool(_hapticsPrefKey, enabled);
    notifyListeners();
  }

  void syncSystemOverlay(Brightness platformBrightness) {
    final bool isDark = _themeMode == ThemeMode.dark ||
        (_themeMode == ThemeMode.system && platformBrightness == Brightness.dark);
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
    );
  }
}
