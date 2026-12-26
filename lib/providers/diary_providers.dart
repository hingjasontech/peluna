import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/models/calendar_view_mode.dart';
import 'package:peluna/models/diary_draft.dart';
import 'package:peluna/models/diary_model.dart';
import 'package:peluna/providers/app_providers.dart';

import 'package:peluna/utils/utils.dart';

/// The day currently selected on the home calendar.
class SelectedDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => dateOnly(ref.read(nowProvider)());

  void select(DateTime day) => state = dateOnly(day);
}

final selectedDateProvider = NotifierProvider<SelectedDateNotifier, DateTime>(
  SelectedDateNotifier.new,
);

/// The calendar day currently focused in the home calendar header/viewport.
class FocusedDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => dateOnly(ref.read(nowProvider)());

  void focus(DateTime day) => state = dateOnly(day);
}

final focusedDateProvider = NotifierProvider<FocusedDateNotifier, DateTime>(
  FocusedDateNotifier.new,
);

/// Current granularity of the home calendar (week, month, or year).
class CalendarViewModeNotifier extends Notifier<CalendarViewMode> {
  @override
  CalendarViewMode build() => CalendarViewMode.month;

  void select(CalendarViewMode mode) => state = mode;
}

final calendarViewModeProvider =
    NotifierProvider<CalendarViewModeNotifier, CalendarViewMode>(
      CalendarViewModeNotifier.new,
    );

/// A counter that ticks on every change to the diary box.
///
/// Providers that must react to box changes watch this. It counts up (1, 2, 3...)
/// instead of exposing the change itself, because Riverpod skips notifying
/// listeners when the new state equals the previous one. A `StreamProvider<void>`
/// emits `AsyncData(null)` every time, and `AsyncData(null) == AsyncData(null)`,
/// so only the first change would ever refresh its dependents. A distinct value
/// per change guarantees every dependent rebuilds.
class DiaryRevisionNotifier extends Notifier<int> {
  @override
  int build() {
    final subscription = ref
        .watch(diaryRepositoryProvider)
        .changes
        .listen((_) => state++);
    ref.onDispose(subscription.cancel);
    return 0;
  }
}

final diaryRevisionProvider = NotifierProvider<DiaryRevisionNotifier, int>(
  DiaryRevisionNotifier.new,
);

/// The saved diary for [selectedDateProvider], or null when there is none.
///
/// Derived, never stored: it recomputes from the date and the box, so imports,
/// deletions and edits can never leave it stale.
final selectedDiaryProvider = Provider<Diary?>((ref) {
  final date = ref.watch(selectedDateProvider);
  ref.watch(diaryRevisionProvider);
  return ref.watch(diaryRepositoryProvider).getByDate(date);
});

/// A distinct tag paired with how many saved diaries use it.
typedef TagUsage = ({String tag, int count});

/// Every distinct tag used by any saved diary along with its usage count,
/// sorted by most used first (alphabetical tie-breaker).
final tagCountsProvider = Provider<List<TagUsage>>((ref) {
  ref.watch(diaryRevisionProvider);

  final spellings = <String, String>{};
  final counts = <String, int>{};
  for (final diary in ref.watch(diaryRepositoryProvider).getAll()) {
    final seenInDiary = <String>{};
    for (final tag in diary.tags ?? const <String>[]) {
      final trimmed = tag.trim();
      if (trimmed.isEmpty) continue;
      final key = trimmed.toLowerCase();
      spellings.putIfAbsent(key, () => trimmed);
      if (seenInDiary.add(key)) {
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }
  }

  final entries =
      [
        for (final entry in spellings.entries)
          (tag: entry.value, count: counts[entry.key] ?? 0),
      ]..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;
        return a.tag.toLowerCase().compareTo(b.tag.toLowerCase());
      });
  return List<TagUsage>.unmodifiable(entries);
});

/// Every distinct tag used by any saved diary, sorted for display.
///
/// Watches [diaryRevisionProvider] so the list refreshes as soon as an entry is
/// saved, deleted or imported. This is what lets the tag editor suggest tags
/// from the entire app, not just the entry currently being edited.
final allTagsProvider = Provider<List<String>>((ref) {
  final sorted = [for (final item in ref.watch(tagCountsProvider)) item.tag]
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return List<String>.unmodifiable(sorted);
});

/// Editable state for the diary of a specific day.
class DiaryEditorNotifier extends Notifier<DiaryDraft> {
  DiaryEditorNotifier(this.date);

  final DateTime date;

  @override
  DiaryDraft build() {
    final existing = ref.read(diaryRepositoryProvider).getByDate(date);
    return DiaryDraft.fromDiary(date, existing);
  }

  void setContent(String value) => state = state.copyWith(content: value);

  void setScore(int? score) =>
      state = state.copyWith(score: score, clearScore: score == null);

  void setWeather(String? weather) =>
      state = state.copyWith(weather: weather, clearWeather: weather == null);

  void setTags(List<String> tags) =>
      state = state.copyWith(tags: List<String>.from(tags));

  Future<void> save() =>
      ref.read(diaryRepositoryProvider).save(state.toDiary());
}

final diaryEditorProvider =
    NotifierProvider.family<DiaryEditorNotifier, DiaryDraft, DateTime>(
      DiaryEditorNotifier.new,
      isAutoDispose: true,
    );
