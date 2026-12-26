import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:peluna/config/themes/app_themes.dart';
import 'package:peluna/config/themes/theme_spec.dart';

/// Human-readable names for the three theme modes.
extension ThemeModeLabel on ThemeMode {
  String get label => switch (this) {
    ThemeMode.system => 'Follow system',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  /// Parses the value stored in the settings box.
  static ThemeMode fromStorage(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}

/// The selected theme plus the per-theme customizations the user has made.
///
/// Customizations are kept for every theme, so switching to Catppuccin and
/// back to Material does not lose either setup.
class ThemeSettings {
  const ThemeSettings({
    required this.themeId,
    this.overrides = const <String, Map<String, String>>{},
  });

  final String themeId;
  final Map<String, Map<String, String>> overrides;

  ThemeSpec get spec => AppThemes.byId(themeId);

  /// The active theme's options, with defaults filled in.
  Map<String, String> get options => optionsFor(spec);

  Map<String, String> optionsFor(ThemeSpec spec) =>
      spec.normalize(overrides[spec.id] ?? const <String, String>{});

  bool isCustomized(ThemeSpec spec) {
    final current = optionsFor(spec);
    return spec.defaultOptions.entries.any(
      (entry) => current[entry.key] != entry.value,
    );
  }

  ThemeSettings withTheme(String id) =>
      ThemeSettings(themeId: id, overrides: overrides);

  ThemeSettings withOption(String themeId, String optionId, String value) {
    final next = <String, Map<String, String>>{
      for (final entry in overrides.entries)
        entry.key: Map<String, String>.from(entry.value),
    };
    final themeOverrides = next.putIfAbsent(themeId, () => <String, String>{});
    themeOverrides[optionId] = value;
    return ThemeSettings(themeId: this.themeId, overrides: next);
  }

  ThemeSettings resetTheme(String themeId) {
    final next = <String, Map<String, String>>{
      for (final entry in overrides.entries)
        if (entry.key != themeId)
          entry.key: Map<String, String>.from(entry.value),
    };
    return ThemeSettings(themeId: this.themeId, overrides: next);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ThemeSettings || other.themeId != themeId) return false;
    if (other.overrides.length != overrides.length) return false;
    for (final entry in overrides.entries) {
      if (!mapEquals(other.overrides[entry.key], entry.value)) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    themeId,
    Object.hashAllUnordered(
      overrides.entries.map(
        (entry) => Object.hash(
          entry.key,
          Object.hashAllUnordered(
            entry.value.entries.map((kv) => Object.hash(kv.key, kv.value)),
          ),
        ),
      ),
    ),
  );
}
