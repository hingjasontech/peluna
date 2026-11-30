import 'dart:math' as math;

import 'package:flutter/material.dart';

/// How a theme option is presented in the customization screen.
enum ThemeOptionKind { color, choice }

/// One selectable color for a [ThemeOption].
class ThemeColorChoice {
  const ThemeColorChoice({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;
}

/// One selectable value for a non-color [ThemeOption].
class ThemeChoice {
  const ThemeChoice({required this.value, required this.label});

  final String value;
  final String label;
}

/// A knob a theme exposes to the user, such as its accent color.
class ThemeOption {
  const ThemeOption.color({
    required this.id,
    required this.label,
    required this.description,
    required this.colors,
    required this.defaultValue,
  }) : kind = ThemeOptionKind.color,
       choices = const <ThemeChoice>[];

  const ThemeOption.choice({
    required this.id,
    required this.label,
    required this.description,
    required this.choices,
    required this.defaultValue,
  }) : kind = ThemeOptionKind.choice,
       colors = const <ThemeColorChoice>[];

  final String id;
  final String label;
  final String description;
  final String defaultValue;
  final ThemeOptionKind kind;
  final List<ThemeColorChoice> colors;
  final List<ThemeChoice> choices;

  Color? colorFor(String value) {
    for (final choice in colors) {
      if (choice.value == value) return choice.color;
    }
    return null;
  }

  bool accepts(String value) {
    return switch (kind) {
      ThemeOptionKind.color => colors.any((choice) => choice.value == value),
      ThemeOptionKind.choice => choices.any((choice) => choice.value == value),
    };
  }
}

/// A selectable app design: Material, Catppuccin, Nord, ...
abstract class ThemeSpec {
  const ThemeSpec();

  String get id;
  String get label;
  String get description;

  /// Options shown on the theme's customization screen, in display order.
  List<ThemeOption> get options;

  ThemeData build(Brightness brightness, Map<String, String> options);

  /// The color painted for [value] on the customization screen.
  ///
  /// Themes whose swatch colors change with the active flavor override this;
  /// the default is the swatch color declared by the option itself.
  Color? previewColor(
    ThemeOption option,
    String value,
    Brightness brightness,
    Map<String, String> options,
  ) => option.colorFor(value);

  Map<String, String> get defaultOptions => {
    for (final option in options) option.id: option.defaultValue,
  };

  /// Fills missing values with defaults and drops values this theme does not
  /// know, so an older or hand-edited settings blob can never break startup.
  Map<String, String> normalize(Map<String, String> raw) {
    final result = defaultOptions;
    for (final option in options) {
      final value = raw[option.id];
      if (value != null && option.accepts(value)) {
        result[option.id] = value;
      }
    }
    return result;
  }
}

/// Black or white, whichever is easier to read on [background].
Color readableOn(Color background) {
  final dark = const Color(0xFF11111B);
  final onWhite = _contrast(background, Colors.white);
  final onDark = _contrast(background, dark);
  return onWhite >= onDark ? Colors.white : dark;
}

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  final lighter = math.max(first, second);
  final darker = math.min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Shared component styling for the hand-built palettes (Catppuccin, Nord).
///
/// Material keeps its stock component themes so the default look stays
/// exactly what Peluna shipped before themes existed.
ThemeData paletteTheme({
  required Brightness brightness,
  required ColorScheme scheme,
  required Color background,
  required Color card,
  required Color navigationBar,
  required Color divider,
  required Color dialog,
}) {
  final base = ThemeData(brightness: brightness, colorScheme: scheme);

  return base.copyWith(
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: background,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(color: card, surfaceTintColor: Colors.transparent),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: navigationBar,
      indicatorColor: scheme.primary.withValues(alpha: 0.24),
    ),
    dividerTheme: DividerThemeData(color: divider),
    dialogTheme: DialogThemeData(backgroundColor: dialog),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(color: scheme.onInverseSurface),
    ),
  );
}
