import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/models/date_format_option.dart';
import 'package:peluna/models/week_start.dart';
import 'package:peluna/providers/app_providers.dart';

/// Whether scores are shown on the home calendar.
///
/// Source of truth is [settingsRepositoryProvider]; the value is loaded once
/// and written back on change, so the UI never touches the settings box.
class ShowCalendarScoreNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(settingsRepositoryProvider).showCalendarScore;

  Future<void> toggle() => setVisible(!state);

  Future<void> setVisible(bool value) async {
    state = value;
    await ref.read(settingsRepositoryProvider).setShowCalendarScore(value);
  }
}

final showCalendarScoreProvider =
    NotifierProvider<ShowCalendarScoreNotifier, bool>(
      ShowCalendarScoreNotifier.new,
    );

/// Which day the home calendar's week starts on.
///
/// Source of truth is [settingsRepositoryProvider]; the value is loaded once
/// and written back on change, so the UI never touches the settings box.
class WeekStartNotifier extends Notifier<WeekStart> {
  @override
  WeekStart build() => ref.read(settingsRepositoryProvider).weekStart;

  Future<void> select(WeekStart value) async {
    state = value;
    await ref.read(settingsRepositoryProvider).setWeekStart(value);
  }
}

final weekStartProvider = NotifierProvider<WeekStartNotifier, WeekStart>(
  WeekStartNotifier.new,
);

/// How diary dates are formatted in the UI, defaulting to `YYYY-MM-DD`.
class DateFormatNotifier extends Notifier<DateFormatOption> {
  @override
  DateFormatOption build() => ref.read(settingsRepositoryProvider).dateFormat;

  Future<void> select(DateFormatOption value) async {
    state = value;
    await ref.read(settingsRepositoryProvider).setDateFormat(value);
  }
}

final dateFormatProvider =
    NotifierProvider<DateFormatNotifier, DateFormatOption>(
      DateFormatNotifier.new,
    );
