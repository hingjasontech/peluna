import 'package:flutter/material.dart';

import 'package:peluna/config/themes/theme_spec.dart';

/// The Catppuccin palette with Latte for light mode and the three dark
/// flavors (Frappé, Macchiato, Mocha) for dark mode.
class CatppuccinThemeSpec extends ThemeSpec {
  const CatppuccinThemeSpec();

  static const List<ThemeColorChoice> _accentChoices = [
    ThemeColorChoice(
      value: 'rosewater',
      label: 'Rosewater',
      color: Color(0xFFF5E0DC),
    ),
    ThemeColorChoice(
      value: 'flamingo',
      label: 'Flamingo',
      color: Color(0xFFF2CDCD),
    ),
    ThemeColorChoice(value: 'pink', label: 'Pink', color: Color(0xFFF5C2E7)),
    ThemeColorChoice(value: 'mauve', label: 'Mauve', color: Color(0xFFCBA6F7)),
    ThemeColorChoice(value: 'red', label: 'Red', color: Color(0xFFF38BA8)),
    ThemeColorChoice(
      value: 'maroon',
      label: 'Maroon',
      color: Color(0xFFEBA0AC),
    ),
    ThemeColorChoice(value: 'peach', label: 'Peach', color: Color(0xFFFAB387)),
    ThemeColorChoice(
      value: 'yellow',
      label: 'Yellow',
      color: Color(0xFFF9E2AF),
    ),
    ThemeColorChoice(value: 'green', label: 'Green', color: Color(0xFFA6E3A1)),
    ThemeColorChoice(value: 'teal', label: 'Teal', color: Color(0xFF94E2D5)),
    ThemeColorChoice(value: 'sky', label: 'Sky', color: Color(0xFF89DCEB)),
    ThemeColorChoice(
      value: 'sapphire',
      label: 'Sapphire',
      color: Color(0xFF74C7EC),
    ),
    ThemeColorChoice(value: 'blue', label: 'Blue', color: Color(0xFF89B4FA)),
    ThemeColorChoice(
      value: 'lavender',
      label: 'Lavender',
      color: Color(0xFFB4BEFE),
    ),
  ];

  @override
  String get id => 'catppuccin';

  @override
  String get label => 'Catppuccin';

  @override
  String get description =>
      'Soft pastel palette. Latte in light mode, your pick of the dark '
      'flavors in dark mode.';

  @override
  List<ThemeOption> get options => const [
    ThemeOption.color(
      id: 'accent',
      label: 'Accent color',
      description: 'Used for buttons, highlights, and the selected tab.',
      colors: _accentChoices,
      defaultValue: 'mauve',
    ),
    ThemeOption.choice(
      id: 'darkFlavor',
      label: 'Dark flavor',
      description: 'Which Catppuccin palette dark mode uses.',
      choices: [
        ThemeChoice(value: 'mocha', label: 'Mocha'),
        ThemeChoice(value: 'macchiato', label: 'Macchiato'),
        ThemeChoice(value: 'frappe', label: 'Frappé'),
      ],
      defaultValue: 'mocha',
    ),
  ];

  @override
  Color? previewColor(
    ThemeOption option,
    String value,
    Brightness brightness,
    Map<String, String> options,
  ) {
    if (option.id != 'accent') return option.colorFor(value);
    return _paletteFor(brightness, options).accents[value];
  }

  @override
  ThemeData build(Brightness brightness, Map<String, String> options) {
    final palette = _paletteFor(brightness, options);
    final accent = palette.accents[options['accent']] ?? palette.mauve;
    final onAccent = readableOn(accent);
    final red = palette.accents['red']!;
    final lavender = palette.accents['lavender']!;

    final scheme = ColorScheme(
      brightness: palette.brightness,
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accent,
      onPrimaryContainer: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      secondaryContainer: palette.surface1,
      onSecondaryContainer: palette.text,
      tertiary: lavender,
      onTertiary: readableOn(lavender),
      tertiaryContainer: palette.surface1,
      onTertiaryContainer: palette.text,
      error: red,
      onError: readableOn(red),
      errorContainer: red,
      onErrorContainer: readableOn(red),
      surface: palette.base,
      onSurface: palette.text,
      onSurfaceVariant: palette.subtext0,
      surfaceContainerLowest: palette.crust,
      surfaceContainerLow: palette.mantle,
      surfaceContainer: palette.base,
      surfaceContainerHigh: palette.surface0,
      surfaceContainerHighest: palette.surface0,
      outline: palette.overlay1,
      outlineVariant: palette.surface1,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: palette.text,
      onInverseSurface: palette.base,
      inversePrimary: accent,
      surfaceTint: accent,
    );

    return paletteTheme(
      brightness: palette.brightness,
      scheme: scheme,
      background: palette.base,
      card: palette.surface0,
      navigationBar: palette.mantle,
      divider: palette.surface1,
      dialog: palette.surface0,
    );
  }

  _CatppuccinPalette _paletteFor(
    Brightness brightness,
    Map<String, String> options,
  ) {
    if (brightness == Brightness.light) return _latte;
    return switch (options['darkFlavor']) {
      'frappe' => _frappe,
      'macchiato' => _macchiato,
      _ => _mocha,
    };
  }
}

class _CatppuccinPalette {
  const _CatppuccinPalette({
    required this.brightness,
    required this.base,
    required this.mantle,
    required this.crust,
    required this.text,
    required this.subtext0,
    required this.overlay1,
    required this.surface0,
    required this.surface1,
    required this.accents,
  });

  final Brightness brightness;
  final Color base;
  final Color mantle;
  final Color crust;
  final Color text;
  final Color subtext0;
  final Color overlay1;
  final Color surface0;
  final Color surface1;
  final Map<String, Color> accents;

  Color get mauve => accents['mauve']!;
}

const _latte = _CatppuccinPalette(
  brightness: Brightness.light,
  base: Color(0xFFEFF1F5),
  mantle: Color(0xFFE6E9EF),
  crust: Color(0xFFDCE0E8),
  text: Color(0xFF4C4F69),
  subtext0: Color(0xFF6C6F85),
  overlay1: Color(0xFF8C8FA1),
  surface0: Color(0xFFCCD0DA),
  surface1: Color(0xFFBCC0CC),
  accents: {
    'rosewater': Color(0xFFDC8A78),
    'flamingo': Color(0xFFDD7878),
    'pink': Color(0xFFEA76CB),
    'mauve': Color(0xFF8839EF),
    'red': Color(0xFFD20F39),
    'maroon': Color(0xFFE64553),
    'peach': Color(0xFFFE640B),
    'yellow': Color(0xFFDF8E1D),
    'green': Color(0xFF40A02B),
    'teal': Color(0xFF179299),
    'sky': Color(0xFF04A5E5),
    'sapphire': Color(0xFF209FB5),
    'blue': Color(0xFF1E66F5),
    'lavender': Color(0xFF7287FD),
  },
);

const _frappe = _CatppuccinPalette(
  brightness: Brightness.dark,
  base: Color(0xFF303446),
  mantle: Color(0xFF292C3C),
  crust: Color(0xFF232634),
  text: Color(0xFFC6D0F5),
  subtext0: Color(0xFFA5ADCE),
  overlay1: Color(0xFF838BA7),
  surface0: Color(0xFF414559),
  surface1: Color(0xFF51576D),
  accents: {
    'rosewater': Color(0xFFF2D5CF),
    'flamingo': Color(0xFFEEBEBE),
    'pink': Color(0xFFF4B8E4),
    'mauve': Color(0xFFCA9EE6),
    'red': Color(0xFFE78284),
    'maroon': Color(0xFFEA999C),
    'peach': Color(0xFFEF9F76),
    'yellow': Color(0xFFE5C890),
    'green': Color(0xFFA6D189),
    'teal': Color(0xFF81C8BE),
    'sky': Color(0xFF99D1DB),
    'sapphire': Color(0xFF85C1DC),
    'blue': Color(0xFF8CAAEE),
    'lavender': Color(0xFFBABBF1),
  },
);

const _macchiato = _CatppuccinPalette(
  brightness: Brightness.dark,
  base: Color(0xFF24273A),
  mantle: Color(0xFF1E2030),
  crust: Color(0xFF181926),
  text: Color(0xFFCAD3F5),
  subtext0: Color(0xFFA5ADCB),
  overlay1: Color(0xFF8087A2),
  surface0: Color(0xFF363A4F),
  surface1: Color(0xFF494D64),
  accents: {
    'rosewater': Color(0xFFF4DBD6),
    'flamingo': Color(0xFFF0C6C6),
    'pink': Color(0xFFF5BDE6),
    'mauve': Color(0xFFC6A0F6),
    'red': Color(0xFFED8796),
    'maroon': Color(0xFFEE99A0),
    'peach': Color(0xFFF5A97F),
    'yellow': Color(0xFFEED49F),
    'green': Color(0xFFA6DA95),
    'teal': Color(0xFF8BD5CA),
    'sky': Color(0xFF91D7E3),
    'sapphire': Color(0xFF7DC4E4),
    'blue': Color(0xFF8AADF4),
    'lavender': Color(0xFFB7BDF8),
  },
);

const _mocha = _CatppuccinPalette(
  brightness: Brightness.dark,
  base: Color(0xFF1E1E2E),
  mantle: Color(0xFF181825),
  crust: Color(0xFF11111B),
  text: Color(0xFFCDD6F4),
  subtext0: Color(0xFFA6ADC8),
  overlay1: Color(0xFF7F849C),
  surface0: Color(0xFF313244),
  surface1: Color(0xFF45475A),
  accents: {
    'rosewater': Color(0xFFF5E0DC),
    'flamingo': Color(0xFFF2CDCD),
    'pink': Color(0xFFF5C2E7),
    'mauve': Color(0xFFCBA6F7),
    'red': Color(0xFFF38BA8),
    'maroon': Color(0xFFEBA0AC),
    'peach': Color(0xFFFAB387),
    'yellow': Color(0xFFF9E2AF),
    'green': Color(0xFFA6E3A1),
    'teal': Color(0xFF94E2D5),
    'sky': Color(0xFF89DCEB),
    'sapphire': Color(0xFF74C7EC),
    'blue': Color(0xFF89B4FA),
    'lavender': Color(0xFFB4BEFE),
  },
);
