
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppThemeController {
  AppThemeController._();

  static const String _themeKey = 'nexora_dark_mode';

  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  static bool get isDarkMode =>
      themeMode.value == ThemeMode.dark;

  // Load the previously saved theme when the application starts.
  static Future<void> initialize() async {
    try {
      final preferences = await SharedPreferences.getInstance();

      final savedDarkMode =
          preferences.getBool(_themeKey);

      if (savedDarkMode != null) {
        themeMode.value = savedDarkMode
            ? ThemeMode.dark
            : ThemeMode.light;
      }
    } catch (error) {
      debugPrint('Unable to load saved theme: $error');
    }
  }

  // Change the application theme and save the preference.
  static void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    _saveTheme(mode);
  }

  // Toggle between Light Mode and Dark Mode.
  static void toggleTheme() {
    setThemeMode(
      isDarkMode ? ThemeMode.light : ThemeMode.dark,
    );
  }

  // Persist the selected theme locally.
  static Future<void> _saveTheme(ThemeMode mode) async {
    try {
      final preferences = await SharedPreferences.getInstance();

      await preferences.setBool(
        _themeKey,
        mode == ThemeMode.dark,
      );
    } catch (error) {
      debugPrint('Unable to save theme: $error');
    }
  }
}
