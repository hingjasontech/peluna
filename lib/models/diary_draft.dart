import 'package:flutter/foundation.dart';

import 'package:peluna/models/diary_model.dart';

/// In-progress state of a diary entry while it is being edited.
class DiaryDraft {
  const DiaryDraft({
    required this.date,
    this.content = '',
    this.score,
    this.weather,
    this.tags = const <String>[],
  });

  /// Builds a draft from an existing [diary], or an empty one when it is null.
  factory DiaryDraft.fromDiary(DateTime date, Diary? diary) {
    if (diary == null) {
      return DiaryDraft(date: date);
    }
    return DiaryDraft(
      date: date,
      content: diary.content ?? '',
      score: diary.score,
      weather: diary.weather,
      tags: List<String>.unmodifiable(diary.tags ?? const <String>[]),
    );
  }

  final DateTime date;
  final String content;
  final int? score;
  final String? weather;
  final List<String> tags;

  /// Whether this draft differs from the stored [existing] entry.
  ///
  /// An untouched draft for a day without a saved diary returns false, so
  /// browsing or backing out of an empty day does not create blank entries.
  bool hasChangesFrom(Diary? existing) {
    if (existing == null) {
      return content.isNotEmpty ||
          score != null ||
          weather != null ||
          tags.isNotEmpty;
    }
    return content != (existing.content ?? '') ||
        score != existing.score ||
        weather != existing.weather ||
        !listEquals(tags, existing.tags ?? const <String>[]);
  }

  DiaryDraft copyWith({
    String? content,
    int? score,
    String? weather,
    List<String>? tags,
    bool clearScore = false,
    bool clearWeather = false,
  }) {
    return DiaryDraft(
      date: date,
      content: content ?? this.content,
      score: clearScore ? null : score ?? this.score,
      weather: clearWeather ? null : weather ?? this.weather,
      tags: tags != null ? List<String>.unmodifiable(tags) : this.tags,
    );
  }

  Diary toDiary() =>
      Diary(date, content, score, weather, List<String>.from(tags));

  @override
  bool operator ==(Object other) {
    return other is DiaryDraft &&
        other.date == date &&
        other.content == content &&
        other.score == score &&
        other.weather == weather &&
        listEquals(other.tags, tags);
  }

  @override
  int get hashCode =>
      Object.hash(date, content, score, weather, Object.hashAll(tags));
}
