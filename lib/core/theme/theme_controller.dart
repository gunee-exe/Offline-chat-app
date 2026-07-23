import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/prefs.dart';

/// Holds the app-wide [ThemeMode]. Hydrates from local prefs on startup and
/// writes changes back, so the choice survives restarts.
class ThemeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(appPrefsProvider).themeMode;

  void set(ThemeMode mode) {
    state = mode;
    ref.read(appPrefsProvider).setThemeMode(mode);
  }

  void toggle() {
    set(switch (state) {
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.light,
      ThemeMode.system => ThemeMode.light,
    });
  }
}

final themeControllerProvider =
    NotifierProvider<ThemeController, ThemeMode>(ThemeController.new);
