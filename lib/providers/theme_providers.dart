import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/models/theme_settings.dart';
import 'package:peluna/providers/app_providers.dart';

/// Whether the app follows the system brightness or forces light/dark.
///
/// Source of truth is [settingsRepositoryProvider]; the value is loaded once
/// and written back on change, so the UI never touches the settings box.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(settingsRepositoryProvider).themeMode;

  Future<void> select(ThemeMode value) async {
    state = value;
    await ref.read(settingsRepositoryProvider).setThemeMode(value);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// The selected theme plus each theme's saved customizations.
class ThemeSettingsNotifier extends Notifier<ThemeSettings> {
  @override
  ThemeSettings build() => ref.read(settingsRepositoryProvider).themeSettings;

  Future<void> selectTheme(String id) async {
    state = state.withTheme(id);
    await _save();
  }

  Future<void> setOption(String themeId, String optionId, String value) async {
    state = state.withOption(themeId, optionId, value);
    await _save();
  }

  Future<void> resetTheme(String themeId) async {
    state = state.resetTheme(themeId);
    await _save();
  }

  Future<void> resetAll() async {
    state = state.resetAll();
    await _save();
  }

  Future<void> _save() =>
      ref.read(settingsRepositoryProvider).saveThemeSettings(state);
}

final themeSettingsProvider =
    NotifierProvider<ThemeSettingsNotifier, ThemeSettings>(
      ThemeSettingsNotifier.new,
    );
