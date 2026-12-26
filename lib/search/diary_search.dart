import 'package:flutter/foundation.dart';

import 'package:peluna/config/constant.dart';
import 'package:peluna/models/diary_model.dart';
import 'package:peluna/utils/utils.dart';

/// Which fields the keyword input matches against.
enum DiarySearchScope {
  all('All'),
  content('Content'),
  tags('Tags');

  const DiarySearchScope(this.label);

  final String label;
}

/// Sort orders available on the search screen.
enum DiarySearchSort {
  newest('Newest first'),
  oldest('Oldest first'),
  highestScore('Highest score'),
  lowestScore('Lowest score'),
  relevance('Most relevant');

  const DiarySearchSort(this.label);

  final String label;
}

/// Complete query state for searching, filtering, and sorting diaries.
class DiarySearchQuery {
  const DiarySearchQuery({
    this.text = '',
    this.scope = DiarySearchScope.all,
    this.scores = const <int>{},
    this.includeUnscored = false,
    this.weathers = const <String>{},
    this.tags = const <String>{},
    this.startDate,
    this.endDate,
    this.sort = DiarySearchSort.newest,
  });

  final String text;
  final DiarySearchScope scope;
  final Set<int> scores;
  final bool includeUnscored;
  final Set<String> weathers;
  final Set<String> tags;
  final DateTime? startDate;
  final DateTime? endDate;
  final DiarySearchSort sort;

  bool get hasKeyword => text.trim().isNotEmpty;

  bool get hasDateRange => startDate != null || endDate != null;

  bool get hasScoreFilter => scores.isNotEmpty || includeUnscored;

  int get nonTagFilterCount {
    var count = 0;
    if (hasScoreFilter) count++;
    if (weathers.isNotEmpty) count++;
    if (hasDateRange) count++;
    return count;
  }

  bool get hasNonTagFilters => nonTagFilterCount > 0;

  int get activeFilterCount {
    var count = nonTagFilterCount;
    if (scope != DiarySearchScope.all) count++;
    if (tags.isNotEmpty) count++;
    return count;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  bool get isEmpty => !hasKeyword && !hasActiveFilters;

  DiarySearchQuery copyWith({
    String? text,
    DiarySearchScope? scope,
    Set<int>? scores,
    bool? includeUnscored,
    Set<String>? weathers,
    Set<String>? tags,
    DateTime? startDate,
    DateTime? endDate,
    bool clearDateRange = false,
    DiarySearchSort? sort,
  }) {
    return DiarySearchQuery(
      text: text ?? this.text,
      scope: scope ?? this.scope,
      scores: scores != null ? Set<int>.unmodifiable(scores) : this.scores,
      includeUnscored: includeUnscored ?? this.includeUnscored,
      weathers: weathers != null
          ? Set<String>.unmodifiable(weathers)
          : this.weathers,
      tags: tags != null ? Set<String>.unmodifiable(tags) : this.tags,
      startDate: clearDateRange ? null : startDate ?? this.startDate,
      endDate: clearDateRange ? null : endDate ?? this.endDate,
      sort: sort ?? this.sort,
    );
  }

  DiarySearchQuery clearNonTagFilters() {
    return DiarySearchQuery(text: text, tags: tags, sort: sort);
  }

  DiarySearchQuery clearFilters() {
    return DiarySearchQuery(text: text, sort: sort);
  }

  @override
  bool operator ==(Object other) {
    return other is DiarySearchQuery &&
        other.text == text &&
        other.scope == scope &&
        setEquals(other.scores, scores) &&
        other.includeUnscored == includeUnscored &&
        setEquals(other.weathers, weathers) &&
        setEquals(other.tags, tags) &&
        other.startDate == startDate &&
        other.endDate == endDate &&
        other.sort == sort;
  }

  @override
  int get hashCode => Object.hash(
    text,
    scope,
    Object.hashAllUnordered(scores),
    includeUnscored,
    Object.hashAllUnordered(weathers),
    Object.hashAllUnordered(tags),
    startDate,
    endDate,
    sort,
  );
}

/// One matching diary along with relevance score and matched keyword terms.
class DiarySearchResult {
  const DiarySearchResult({
    required this.diary,
    required this.relevance,
    required this.matchedTerms,
  });

  final Diary diary;
  final int relevance;
  final List<String> matchedTerms;
}

const List<String> _monthNames = [
  'january',
  'february',
  'march',
  'april',
  'may',
  'june',
  'july',
  'august',
  'september',
  'october',
  'november',
  'december',
];

/// Filters, scores, and sorts [diaries] according to [query].
List<DiarySearchResult> searchDiaries(
  Iterable<Diary> diaries,
  DiarySearchQuery query,
) {
  final rawPhrase = query.text.trim().toLowerCase();
  final terms = rawPhrase.isEmpty
      ? const <String>[]
      : rawPhrase
            .split(RegExp(r'\s+'))
            .where((term) => term.isNotEmpty)
            .toList(growable: false);

  final start = query.startDate == null ? null : dateOnly(query.startDate!);
  final end = query.endDate == null ? null : dateOnly(query.endDate!);
  final requiredTags = query.tags
      .map((tag) => tag.trim().toLowerCase())
      .where((tag) => tag.isNotEmpty)
      .toSet();

  final results = <DiarySearchResult>[];

  for (final diary in diaries) {
    final day = dateOnly(diary.date);

    // Date range filter (inclusive).
    if (start != null && day.isBefore(start)) continue;
    if (end != null && day.isAfter(end)) continue;

    // Score filter.
    if (query.hasScoreFilter) {
      final score = diary.score;
      final isValidScore = score != null && Score.getIndex(score) != -1;
      final matchesScore = isValidScore
          ? query.scores.contains(score)
          : query.includeUnscored;
      if (!matchesScore) continue;
    }

    // Weather filter.
    if (query.weathers.isNotEmpty) {
      final weather = diary.weather;
      if (weather == null || !query.weathers.contains(weather)) continue;
    }

    // Tag filter (every selected tag must exist on the diary, case-insensitive).
    final normalizedTags = (diary.tags ?? const <String>[])
        .map((tag) => tag.trim().toLowerCase())
        .where((tag) => tag.isNotEmpty)
        .toList(growable: false);
    if (requiredTags.isNotEmpty) {
      final tagSet = normalizedTags.toSet();
      if (!requiredTags.every(tagSet.contains)) continue;
    }

    // Keyword search across selected scope.
    var relevance = 0;
    if (terms.isNotEmpty) {
      final contentLower = (diary.content ?? '').toLowerCase();
      final tagsJoined = normalizedTags.join(' ');
      final dateText = _searchableDateText(day);
      final weatherLower = (diary.weather ?? '').toLowerCase();

      final haystack = switch (query.scope) {
        DiarySearchScope.all =>
          '$contentLower $tagsJoined $dateText $weatherLower',
        DiarySearchScope.content => contentLower,
        DiarySearchScope.tags => tagsJoined,
      };

      var matchedAll = true;
      for (final term in terms) {
        final cleanTerm = term.startsWith('#') && term.length > 1
            ? term.substring(1)
            : term;
        final inContent =
            query.scope != DiarySearchScope.tags &&
            contentLower.contains(cleanTerm);
        final inTagExact =
            query.scope != DiarySearchScope.content &&
            normalizedTags.contains(cleanTerm);
        final inTagPartial =
            query.scope != DiarySearchScope.content &&
            tagsJoined.contains(cleanTerm);
        final inHaystack = haystack.contains(cleanTerm);

        if (!inHaystack && !inTagPartial) {
          matchedAll = false;
          break;
        }

        if (inTagExact) relevance += 6;
        if (inTagPartial) relevance += 3;
        if (inContent) {
          relevance += 2 + _countOccurrences(contentLower, cleanTerm);
        } else if (inHaystack) {
          relevance += 1;
        }
      }

      if (!matchedAll) continue;

      if (terms.length > 1 && contentLower.contains(rawPhrase)) {
        relevance += 5;
      }
    }

    results.add(
      DiarySearchResult(
        diary: diary,
        relevance: relevance,
        matchedTerms: terms
            .map(
              (term) => term.startsWith('#') && term.length > 1
                  ? term.substring(1)
                  : term,
            )
            .toList(growable: false),
      ),
    );
  }

  results.sort((a, b) => _compareResults(a, b, query.sort));
  return List<DiarySearchResult>.unmodifiable(results);
}

int _compareResults(
  DiarySearchResult a,
  DiarySearchResult b,
  DiarySearchSort sort,
) {
  final dateA = dateOnly(a.diary.date);
  final dateB = dateOnly(b.diary.date);

  return switch (sort) {
    DiarySearchSort.newest => dateB.compareTo(dateA),
    DiarySearchSort.oldest => dateA.compareTo(dateB),
    DiarySearchSort.highestScore => _compareNullableScore(
      a.diary.score,
      b.diary.score,
      descending: true,
      tieBreak: () => dateB.compareTo(dateA),
    ),
    DiarySearchSort.lowestScore => _compareNullableScore(
      a.diary.score,
      b.diary.score,
      descending: false,
      tieBreak: () => dateB.compareTo(dateA),
    ),
    DiarySearchSort.relevance => () {
      final byRelevance = b.relevance.compareTo(a.relevance);
      return byRelevance != 0 ? byRelevance : dateB.compareTo(dateA);
    }(),
  };
}

int _compareNullableScore(
  int? a,
  int? b, {
  required bool descending,
  required int Function() tieBreak,
}) {
  final validA = a != null && Score.getIndex(a) != -1 ? a : null;
  final validB = b != null && Score.getIndex(b) != -1 ? b : null;
  if (validA == null && validB == null) return tieBreak();
  if (validA == null) return 1; // Unscored entries always sort last.
  if (validB == null) return -1;
  final cmp = descending ? validB.compareTo(validA) : validA.compareTo(validB);
  return cmp != 0 ? cmp : tieBreak();
}

String _searchableDateText(DateTime date) {
  final iso = dateToString(date);
  final month = _monthNames[date.month - 1];
  final weekday = weekdayShortName(date).toLowerCase();
  return '$iso $month ${month.substring(0, 3)} $weekday ${date.year}';
}

int _countOccurrences(String text, String needle) {
  if (needle.isEmpty) return 0;
  var count = 0;
  var start = 0;
  while (true) {
    final index = text.indexOf(needle, start);
    if (index == -1) break;
    count++;
    start = index + needle.length;
    if (count >= 10) break;
  }
  return count;
}
