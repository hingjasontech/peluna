// Themes
import 'package:flutter/material.dart';

import 'package:peluna/config/themes/material_theme.dart';

/// The default Material themes.
///
/// The live theme is built from the user's saved [ThemeSpec]; these are kept
/// as the plain defaults (and are asserted by tests).
abstract final class AppTheme {
  static final ThemeData light = const MaterialThemeSpec().build(
    Brightness.light,
    const {},
  );

  static final ThemeData dark = const MaterialThemeSpec().build(
    Brightness.dark,
    const {},
  );
}
