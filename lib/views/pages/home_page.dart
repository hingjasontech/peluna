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

/// Identifies the lower swipe area below the calendar in widget tests.
const Key homeCalendarSwipeAreaKey = Key('home-calendar-swipe-area');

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

    final calendar = HomeCalendar(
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
    );

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.goNamed('diary'),
        child: const Icon(Icons.add),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: viewMode == CalendarViewMode.year
              ? SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 88),
                  child: calendar,
                )
              : _VerticalCalendarSwipeZone(
                  onSwipeUp: () => ref
                      .read(calendarViewModeProvider.notifier)
                      .select(CalendarViewMode.week),
                  onSwipeDown: () => ref
                      .read(calendarViewModeProvider.notifier)
                      .select(CalendarViewMode.month),
                  child: Column(
                    children: [
                      calendar,
                      Expanded(
                        child: SizedBox(
                          key: homeCalendarSwipeAreaKey,
                          width: double.infinity,
                          child: const SingleChildScrollView(
                            physics: ClampingScrollPhysics(),
                            padding: EdgeInsets.only(top: 12, bottom: 88),
                            child: DiaryCardWidget(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Detects vertical swipes anywhere in the Home body (including the blank
/// space below the calendar) without competing in the gesture arena against
/// horizontal calendar swipes or taps.
class _VerticalCalendarSwipeZone extends StatefulWidget {
  const _VerticalCalendarSwipeZone({
    required this.onSwipeUp,
    required this.onSwipeDown,
    required this.child,
  });

  final VoidCallback onSwipeUp;
  final VoidCallback onSwipeDown;
  final Widget child;

  @override
  State<_VerticalCalendarSwipeZone> createState() =>
      _VerticalCalendarSwipeZoneState();
}

class _VerticalCalendarSwipeZoneState
    extends State<_VerticalCalendarSwipeZone> {
  static const double _minVerticalDistance = 40;

  int? _activePointer;
  Offset? _downPosition;

  void _onPointerDown(PointerDownEvent event) {
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    _downPosition = event.position;
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    final start = _downPosition;
    _activePointer = null;
    _downPosition = null;
    if (start == null) return;

    final dx = event.position.dx - start.dx;
    final dy = event.position.dy - start.dy;
    if (dy.abs() < _minVerticalDistance || dy.abs() <= dx.abs() * 1.3) return;

    if (dy < 0) {
      widget.onSwipeUp();
    } else {
      widget.onSwipeDown();
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _downPosition = null;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: widget.child,
    );
  }
}
