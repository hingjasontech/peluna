import 'package:peluna/config/themes/catppuccin_theme.dart';
import 'package:peluna/config/themes/material_theme.dart';
import 'package:peluna/config/themes/nord_theme.dart';
import 'package:peluna/config/themes/theme_spec.dart';

/// Every theme Peluna ships, in the order the picker shows them.
abstract final class AppThemes {
  static const String defaultId = 'material';

  static const List<ThemeSpec> all = [
    MaterialThemeSpec(),
    CatppuccinThemeSpec(),
    NordThemeSpec(),
  ];

  /// Resolves [id], falling back to the default theme for unknown ids.
  static ThemeSpec byId(String? id) {
    for (final spec in all) {
      if (spec.id == id) return spec;
    }
    return all.first;
  }
}
