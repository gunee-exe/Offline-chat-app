import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small key-value settings that must survive restarts: whether the user has
/// finished setup, their chosen username, and the theme choice. Bulk data
/// (chat history) lives in on-disk JSON files, not here.
class AppPrefs {
  AppPrefs(this._prefs);

  final SharedPreferences _prefs;

  static const _kSetup = 'hasCompletedSetup';
  static const _kUsername = 'username';
  static const _kTheme = 'themeMode';

  bool get hasCompletedSetup => _prefs.getBool(_kSetup) ?? false;

  String? get username => _prefs.getString(_kUsername);

  ThemeMode get themeMode => switch (_prefs.getString(_kTheme)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  /// First-launch completion: store the username and flip the setup flag.
  Future<void> completeSetup(String username) async {
    await _prefs.setString(_kUsername, username);
    await _prefs.setBool(_kSetup, true);
  }

  Future<void> setUsername(String username) =>
      _prefs.setString(_kUsername, username);

  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(_kTheme, mode.name);

  /// Wipe everything — used by "clear all local data" in Settings.
  Future<void> clear() => _prefs.clear();
}

/// Holds the [SharedPreferences] instance. Overridden in `main()` with the
/// value loaded before the app starts, so downstream reads are synchronous.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden in main()'),
);

final appPrefsProvider = Provider<AppPrefs>(
  (ref) => AppPrefs(ref.watch(sharedPreferencesProvider)),
);
