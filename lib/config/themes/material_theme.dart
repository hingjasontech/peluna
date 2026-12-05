import 'package:flutter/material.dart';

import 'package:peluna/config/themes/theme_spec.dart';

/// Peluna's original Material 3 design with a user-selectable seed color.
class MaterialThemeSpec extends ThemeSpec {
  const MaterialThemeSpec();

  static const List<ThemeColorChoice> _accents = [
    ThemeColorChoice(value: 'blue', label: 'Blue', color: Color(0xFF448AFF)),
    ThemeColorChoice(
      value: 'indigo',
      label: 'Indigo',
      color: Color(0xFF5C6BC0),
    ),
    ThemeColorChoice(
      value: 'violet',
      label: 'Violet',
      color: Color(0xFF7C4DFF),
    ),
    ThemeColorChoice(value: 'pink', label: 'Pink', color: Color(0xFFF06292)),
    ThemeColorChoice(value: 'red', label: 'Red', color: Color(0xFFE53935)),
    ThemeColorChoice(
      value: 'orange',
      label: 'Orange',
      color: Color(0xFFFB8C00),
    ),
    ThemeColorChoice(value: 'amber', label: 'Amber', color: Color(0xFFFFB300)),
    ThemeColorChoice(value: 'green', label: 'Green', color: Color(0xFF43A047)),
    ThemeColorChoice(value: 'teal', label: 'Teal', color: Color(0xFF00897B)),
    ThemeColorChoice(value: 'cyan', label: 'Cyan', color: Color(0xFF00ACC1)),
    ThemeColorChoice(value: 'slate', label: 'Slate', color: Color(0xFF607D8B)),
  ];

  @override
  String get id => 'material';

  @override
  String get label => 'Material';

  @override
  String get description =>
      'Clean Material 3 design with a color of your choice.';

  @override
  List<ThemeOption> get options => const [
    ThemeOption.color(
      id: 'accent',
      label: 'Accent color',
      description: 'Seeds every tint, button, and highlight in the app.',
      colors: _accents,
      defaultValue: 'blue',
    ),
  ];

  @override
  ThemeData build(Brightness brightness, Map<String, String> options) {
    final accent = _accent(options['accent']);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );

    return ThemeData(
      brightness: brightness,
      colorScheme: colorScheme,
      // Keep the app bar the same color as the page, even while scrolling
      // under it, so the header never shifts between light and dark captures.
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
    );
  }

  Color _accent(String? value) {
    for (final accent in _accents) {
      if (accent.value == value) return accent.color;
    }
    return _accents.first.color;
  }
}
