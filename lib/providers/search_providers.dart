import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/diary_providers.dart';
import 'package:peluna/search/diary_search.dart';

/// Editable search, filter, and sort state for the search page.
class DiarySearchQueryNotifier extends Notifier<DiarySearchQuery> {
  @override
  DiarySearchQuery build() => const DiarySearchQuery();

  void setText(String text) {
    final wasEmpty = !state.hasKeyword;
    final willBeEmpty = text.trim().isEmpty;

    // Automatically switch to relevance when starting a keyword search from the
    // default newest sort, and return to newest if the search box is cleared.
    var nextSort = state.sort;
    if (wasEmpty && !willBeEmpty && state.sort == DiarySearchSort.newest) {
      nextSort = DiarySearchSort.relevance;
    } else if (!wasEmpty &&
        willBeEmpty &&
        state.sort == DiarySearchSort.relevance) {
      nextSort = DiarySearchSort.newest;
    }

    state = state.copyWith(text: text, sort: nextSort);
  }

  void setScope(DiarySearchScope scope) => state = state.copyWith(scope: scope);

  void toggleScore(int score) {
    final next = Set<int>.from(state.scores);
    if (!next.add(score)) next.remove(score);
    state = state.copyWith(scores: next);
  }

  void toggleUnscored() =>
      state = state.copyWith(includeUnscored: !state.includeUnscored);

  void toggleWeather(String weather) {
    final next = Set<String>.from(state.weathers);
    if (!next.add(weather)) next.remove(weather);
    state = state.copyWith(weathers: next);
  }

  void toggleTag(String tag) {
    final next = Set<String>.from(state.tags);
    final existing = next.cast<String?>().firstWhere(
      (item) => item!.toLowerCase() == tag.toLowerCase(),
      orElse: () => null,
    );
    if (existing != null) {
      next.remove(existing);
    } else {
      next.add(tag);
    }
    state = state.copyWith(tags: next);
  }

  void setDateRange(DateTime start, DateTime end) {
    state = state.copyWith(startDate: start, endDate: end);
  }

  void clearDateRange() => state = state.copyWith(clearDateRange: true);

  void setSort(DiarySearchSort sort) => state = state.copyWith(sort: sort);

  void clearNonTagFilters() => state = state.clearNonTagFilters();

  void clearFilters() => state = state.clearFilters();

  void reset() => state = const DiarySearchQuery();
}

final diarySearchQueryProvider =
    NotifierProvider.autoDispose<DiarySearchQueryNotifier, DiarySearchQuery>(
      DiarySearchQueryNotifier.new,
    );

/// Live search results derived from the diary repository and current query.
final diarySearchResultsProvider =
    Provider.autoDispose<List<DiarySearchResult>>((ref) {
      ref.watch(diaryRevisionProvider);
      final diaries = ref.watch(diaryRepositoryProvider).getAll();
      final query = ref.watch(diarySearchQueryProvider);
      return searchDiaries(diaries, query);
    });
