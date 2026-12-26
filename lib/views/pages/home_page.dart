import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:peluna/models/calendar_view_mode.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/diary_providers.dart';
import 'package:peluna/providers/settings_providers.dart';
import 'package:peluna/utils/utils.dart';
import 'package:peluna/views/widgets/diary_card_widget.dart';
import 'package:peluna/views/widgets/home_calendar.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  void _selectMonthFromYear(WidgetRef ref, DateTime monthDate) {
    final today = dateOnly(ref.read(nowProvider)());
    final targetDay =
        monthDate.year == today.year && monthDate.month == today.month
        ? today
        : monthDate;

    ref.read(focusedDateProvider.notifier).focus(targetDay);
    ref.read(selectedDateProvider.notifier).select(targetDay);
    ref.read(calendarViewModeProvider.notifier).select(CalendarViewMode.month);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep the calendar viewport synced when another screen (Search, Analytics,
    // Diary) changes the selected day.
    ref.listen<DateTime>(selectedDateProvider, (_, next) {
      final normalized = dateOnly(next);
      if (normalized != ref.read(focusedDateProvider)) {
        ref.read(focusedDateProvider.notifier).focus(normalized);
      }
    });

    final now = ref.watch(nowProvider)();
    final focusedDay = ref.watch(focusedDateProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final viewMode = ref.watch(calendarViewModeProvider);
    final showScore = ref.watch(showCalendarScoreProvider);
    final weekStart = ref.watch(weekStartProvider);
    final dateFormat = ref.watch(dateFormatProvider);
    final diaries = ref.watch(diaryRepositoryProvider);

    // Refresh the calendar whenever a diary is added, edited or removed.
    ref.watch(diaryRevisionProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.goNamed('diary'),
        child: const Icon(Icons.add),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 88),
            child: Column(
              children: [
                HomeCalendar(
                  viewMode: viewMode,
                  focusedDay: focusedDay,
                  selectedDate: selectedDate,
                  now: now,
                  showScore: showScore,
                  weekStart: weekStart,
                  dateFormat: dateFormat,
                  diaries: diaries,
                  onViewModeChanged: (mode) =>
                      ref.read(calendarViewModeProvider.notifier).select(mode),
                  onFocusedDayChanged: (day) =>
                      ref.read(focusedDateProvider.notifier).focus(day),
                  onDaySelected: (selectedDay, focused) {
                    ref.read(focusedDateProvider.notifier).focus(focused);
                    ref.read(selectedDateProvider.notifier).select(selectedDay);
                  },
                  onMonthSelected: (month) => _selectMonthFromYear(ref, month),
                ),
                if (viewMode != CalendarViewMode.year) ...[
                  const SizedBox(height: 12),
                  const DiaryCardWidget(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
