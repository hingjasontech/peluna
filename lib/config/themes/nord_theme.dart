import 'package:flutter/material.dart';

import 'package:peluna/config/themes/theme_spec.dart';

/// The Nord palette: Polar Night surfaces with a Frost accent.
class NordThemeSpec extends ThemeSpec {
  const NordThemeSpec();

  static const Color _nord0 = Color(0xFF2E3440);
  static const Color _nord1 = Color(0xFF3B4252);
  static const Color _nord2 = Color(0xFF434C5E);
  static const Color _nord3 = Color(0xFF4C566A);
  static const Color _nord4 = Color(0xFFD8DEE9);
  static const Color _nord5 = Color(0xFFE5E9F0);
  static const Color _nord6 = Color(0xFFECEFF4);
  static const Color _nord7 = Color(0xFF8FBCBB);
  static const Color _nord8 = Color(0xFF88C0D0);
  static const Color _nord10 = Color(0xFF5E81AC);
  static const Color _nord11 = Color(0xFFBF616A);
  static const Color _nord12 = Color(0xFFD08770);
  static const Color _nord13 = Color(0xFFEBCB8B);
  static const Color _nord14 = Color(0xFFA3BE8C);
  static const Color _nord15 = Color(0xFFB48EAD);

  static const List<ThemeColorChoice> _accentChoices = [
    ThemeColorChoice(value: 'frost', label: 'Frost', color: _nord8),
    ThemeColorChoice(value: 'teal', label: 'Teal', color: _nord7),
    ThemeColorChoice(value: 'blue', label: 'Blue', color: _nord10),
    ThemeColorChoice(value: 'red', label: 'Red', color: _nord11),
    ThemeColorChoice(value: 'orange', label: 'Orange', color: _nord12),
    ThemeColorChoice(value: 'yellow', label: 'Yellow', color: _nord13),
    ThemeColorChoice(value: 'green', label: 'Green', color: _nord14),
    ThemeColorChoice(value: 'purple', label: 'Purple', color: _nord15),
  ];

  @override
  String get id => 'nord';

  @override
  String get label => 'Nord';

  @override
  String get description =>
      'Cool arctic blues and muted snow tones, made for long reading '
      'sessions.';

  @override
  List<ThemeOption> get options => const [
    ThemeOption.color(
      id: 'accent',
      label: 'Accent color',
      description: 'Used for buttons, highlights, and the selected tab.',
      colors: _accentChoices,
      defaultValue: 'frost',
    ),
  ];

  @override
  ThemeData build(Brightness brightness, Map<String, String> options) {
    final light = brightness == Brightness.light;
    final accent = _accent(options['accent']);
    final onAccent = readableOn(accent);
    final background = light ? _nord6 : _nord0;
    final card = light ? _nord5 : _nord1;
    final text = light ? _nord0 : _nord6;
    final subtext = light ? _nord3 : _nord4;
    final outline = light ? _nord3 : _nord3;
    final outlineVariant = light ? _nord4 : _nord2;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accent,
      onPrimaryContainer: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      secondaryContainer: light ? _nord4 : _nord2,
      onSecondaryContainer: text,
      tertiary: _nord15,
      onTertiary: readableOn(_nord15),
      tertiaryContainer: light ? _nord4 : _nord2,
      onTertiaryContainer: text,
      error: _nord11,
      onError: readableOn(_nord11),
      errorContainer: _nord11,
      onErrorContainer: readableOn(_nord11),
      surface: background,
      onSurface: text,
      onSurfaceVariant: subtext,
      surfaceContainerLowest: light ? _nord6 : _nord0,
      surfaceContainerLow: card,
      surfaceContainer: background,
      surfaceContainerHigh: card,
      surfaceContainerHighest: card,
      outline: outline,
      outlineVariant: outlineVariant,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: light ? _nord0 : _nord6,
      onInverseSurface: light ? _nord6 : _nord0,
      inversePrimary: accent,
      surfaceTint: accent,
    );

    return paletteTheme(
      brightness: brightness,
      scheme: scheme,
      background: background,
      card: card,
      navigationBar: card,
      divider: outlineVariant,
      dialog: card,
    );
  }

  Color _accent(String? value) {
    for (final choice in _accentChoices) {
      if (choice.value == value) return choice.color;
    }
    return _nord8;
  }
}
