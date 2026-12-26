import 'package:flutter/material.dart';

/// The five daily score values, with their labels, icons, and colors.
abstract final class Score {
  static const List<int> values = [2, 1, 0, -1, -2];
  static const List<String> labels = [
    'Awesome',
    'Good',
    'Neutral',
    'Bad',
    'Awful',
  ];
  static const List<IconData> icons = [
    Icons.sentiment_very_satisfied_outlined,
    Icons.sentiment_satisfied_outlined,
    Icons.sentiment_neutral_outlined,
    Icons.sentiment_dissatisfied_outlined,
    Icons.sentiment_very_dissatisfied_outlined,
  ];

  static final List<Color> colors = List<Color>.unmodifiable([
    Colors.green[600]!,
    Colors.green[400]!,
    Colors.orange,
    Colors.red[400]!,
    Colors.red[600]!,
  ]);

  /// Index of [score] in [values], or -1 when it is not a valid score.
  static int getIndex(int score) => values.indexOf(score);

  /// Formats a numeric score with a leading `+` for positive values.
  static String format(int score) => score > 0 ? '+$score' : '$score';
}

/// Weather presets supported by diary entries.
abstract final class Weather {
  static const List<String> labels = ['Hot', 'Balanced', 'Cold'];

  static const List<IconData> icons = [Icons.sunny, Icons.cloud, Icons.ac_unit];

  /// Index of [weather] in [labels], or -1 when it is unknown.
  static int getIndex(String weather) => labels.indexOf(weather);

  /// Icon for [weather], or null when [weather] is null or unrecognized.
  static IconData? iconFor(String? weather) {
    if (weather == null) return null;
    final index = getIndex(weather);
    return index == -1 ? null : icons[index];
  }
}
