import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:peluna/config/constant.dart';
import 'package:peluna/data/diary_repository.dart';
import 'package:peluna/models/calendar_view_mode.dart';
import 'package:peluna/models/date_format_option.dart';
import 'package:peluna/models/diary_model.dart';
import 'package:peluna/models/week_start.dart';
import 'package:peluna/views/widgets/analytics/analytics_format.dart';
import 'package:peluna/views/widgets/score_circle_widget.dart';

/// Identifies the drag/tap grabber pill that collapses Month ↔ Week view.
const Key calendarDragHandleKey = Key('calendar-drag-handle');

/// Full-bleed calendar supporting Month, Week, and Year views.
///
/// The date title lives in the Home AppBar (tapping it zooms between Month and
/// Year), while the compact handle below toggles or drags between Month and
/// Week views so maximum vertical space stays available for diaries.
class HomeCalendar extends StatelessWidget {
  const HomeCalendar({
    super.key,
    required this.viewMode,
    required this.focusedDay,
    required this.selectedDate,
    required this.now,
    required this.showScore,
    required this.weekStart,
    required this.dateFormat,
    required this.diaries,
    required this.onViewModeChanged,
    required this.onFocusedDayChanged,
    required this.onDaySelected,
    required this.onMonthSelected,
  });

  final CalendarViewMode viewMode;
  final DateTime focusedDay;
  final DateTime selectedDate;
  final DateTime now;
  final bool showScore;
  final WeekStart weekStart;
  final DateFormatOption dateFormat;
  final DiaryRepository diaries;
  final ValueChanged<CalendarViewMode> onViewModeChanged;
  final ValueChanged<DateTime> onFocusedDayChanged;
  final void Function(DateTime selectedDay, DateTime focusedDay) onDaySelected;
  final ValueChanged<DateTime> onMonthSelected;

  DateTime get _firstDay => DateTime.utc(now.year - 50, 1, 1);
  DateTime get _lastDay => DateTime.utc(now.year + 50, 12, 31);

  void _stepYear(int delta) {
    final targetYear = focusedDay.year + delta;
    final minYear = _firstDay.year;
    final maxYear = _lastDay.year;
    final clampedYear = targetYear.clamp(minYear, maxYear);
    final maxDay = DateTime(clampedYear, focusedDay.month + 1, 0).day;
    onFocusedDayChanged(
      DateTime(clampedYear, focusedDay.month, math.min(focusedDay.day, maxDay)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (viewMode == CalendarViewMode.year) {
      return _YearCalendarView(
        year: focusedDay.year,
        selectedDate: selectedDate,
        now: now,
        showScore: showScore,
        weekStart: weekStart,
        diaries: diaries,
        onMonthTap: onMonthSelected,
        onStepYear: _stepYear,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: TableCalendar<Diary>(
            firstDay: _firstDay,
            lastDay: _lastDay,
            focusedDay: focusedDay,
            currentDay: now,
            headerVisible: false,
            availableGestures: AvailableGestures.horizontalSwipe,
            calendarFormat: viewMode == CalendarViewMode.week
                ? CalendarFormat.week
                : CalendarFormat.month,
            availableCalendarFormats: const {
              CalendarFormat.month: 'Month',
              CalendarFormat.week: 'Week',
            },
            startingDayOfWeek: StartingDayOfWeek.values.byName(weekStart.name),
            selectedDayPredicate: (day) => isSameDay(selectedDate, day),
            onDaySelected: onDaySelected,
            onPageChanged: onFocusedDayChanged,
            eventLoader: (day) {
              if (viewMode == CalendarViewMode.month &&
                  day.month != focusedDay.month) {
                return const [];
              }
              final diary = diaries.getByDate(day);
              if (diary == null) return const [];
              final hasVisibleScore =
                  showScore &&
                  diary.score != null &&
                  Score.getIndex(diary.score!) != -1;
              return hasVisibleScore ? const [] : [diary];
            },
            daysOfWeekHeight: 22,
            rowHeight: 46,
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              weekendStyle: TextStyle(
                color: colorScheme.error.withValues(alpha: 0.78),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              isTodayHighlighted: true,
              markersMaxCount: 1,
              todayDecoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              todayTextStyle: TextStyle(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
              selectedDecoration: BoxDecoration(
                color: colorScheme.primary,
                shape: BoxShape.circle,
              ),
              selectedTextStyle: TextStyle(
                color: colorScheme.onPrimary,
                fontWeight: FontWeight.w700,
              ),
              defaultTextStyle: TextStyle(color: colorScheme.onSurface),
              weekendTextStyle: TextStyle(color: colorScheme.onSurface),
              outsideTextStyle: TextStyle(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
              ),
            ),
            calendarBuilders: CalendarBuilders<Diary>(
              markerBuilder: (context, day, events) {
                if (events.isEmpty) return null;
                final isSelected = isSameDay(selectedDate, day);
                return Positioned(
                  bottom: 5,
                  child: Container(
                    width: 4.5,
                    height: 4.5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? colorScheme.onPrimary
                          : colorScheme.primary,
                    ),
                  ),
                );
              },
              prioritizedBuilder: (context, day, focused) {
                final isOutside =
                    viewMode == CalendarViewMode.month &&
                    day.month != focused.month;
                if (isOutside) return const SizedBox.shrink();

                if (!showScore) return null;

                final diary = diaries.getByDate(day);
                if (diary == null || diary.score == null) return null;

                final scoreIndex = Score.getIndex(diary.score!);
                if (scoreIndex < 0 || scoreIndex >= Score.values.length) {
                  return null;
                }

                final isSelected = isSameDay(selectedDate, day);
                final isToday = isSameDay(now, day);

                final Widget scoreCircle = ScoreCircleWidget(
                  index: scoreIndex,
                  size: 32,
                );

                final scoreName = Score.labels[scoreIndex];
                final scoreLabel = Score.format(Score.values[scoreIndex]);
                final tooltipMessage =
                    '${dateFormat.format(day)}: $scoreName ($scoreLabel)';

                if (isSelected) {
                  return Center(
                    child: Tooltip(
                      message: tooltipMessage,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorScheme.primary,
                            width: 2.5,
                          ),
                        ),
                        child: scoreCircle,
                      ),
                    ),
                  );
                }

                if (isToday) {
                  return Center(
                    child: Tooltip(
                      message: tooltipMessage,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorScheme.primary.withValues(alpha: 0.6),
                            width: 1.5,
                          ),
                        ),
                        child: scoreCircle,
                      ),
                    ),
                  );
                }

                return Center(
                  child: Tooltip(message: tooltipMessage, child: scoreCircle),
                );
              },
            ),
          ),
        ),
        _CalendarDragHandle(
          isWeekView: viewMode == CalendarViewMode.week,
          onToggle: () => onViewModeChanged(
            viewMode == CalendarViewMode.week
                ? CalendarViewMode.month
                : CalendarViewMode.week,
          ),
          onCollapseToWeek: () => onViewModeChanged(CalendarViewMode.week),
          onExpandToMonth: () => onViewModeChanged(CalendarViewMode.month),
        ),
      ],
    );
  }
}

/// Subtle grabber pill under the calendar: swipe up/down or tap to switch
/// between Month and Week views.
class _CalendarDragHandle extends StatelessWidget {
  const _CalendarDragHandle({
    required this.isWeekView,
    required this.onToggle,
    required this.onCollapseToWeek,
    required this.onExpandToMonth,
  });

  final bool isWeekView;
  final VoidCallback onToggle;
  final VoidCallback onCollapseToWeek;
  final VoidCallback onExpandToMonth;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: isWeekView ? 'Expand to month view' : 'Collapse to week view',
      child: GestureDetector(
        key: calendarDragHandleKey,
        behavior: HitTestBehavior.opaque,
        onTap: onToggle,
        onVerticalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity < -120) {
            onCollapseToWeek();
          } else if (velocity > 120) {
            onExpandToMonth();
          }
        },
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            Divider(
              height: 1,
              thickness: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-bleed 3×4 year overview with swipe and one-tap adjacent-year buttons.
class _YearCalendarView extends StatelessWidget {
  const _YearCalendarView({
    required this.year,
    required this.selectedDate,
    required this.now,
    required this.showScore,
    required this.weekStart,
    required this.diaries,
    required this.onMonthTap,
    required this.onStepYear,
  });

  final int year;
  final DateTime selectedDate;
  final DateTime now;
  final bool showScore;
  final WeekStart weekStart;
  final DiaryRepository diaries;
  final ValueChanged<DateTime> onMonthTap;
  final ValueChanged<int> onStepYear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -250) {
          onStepYear(1);
        } else if (velocity > 250) {
          onStepYear(-1);
        }
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () => onStepYear(-1),
                  icon: const Icon(Icons.chevron_left, size: 18),
                  label: Text('${year - 1}'),
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.onSurfaceVariant,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                TextButton(
                  onPressed: () => onStepYear(1),
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.onSurfaceVariant,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${year + 1}'),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, size: 18),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 12,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.06,
              ),
              itemBuilder: (context, index) {
                final monthDate = DateTime(year, index + 1, 1);
                return _MiniMonthTile(
                  monthDate: monthDate,
                  selectedDate: selectedDate,
                  now: now,
                  showScore: showScore,
                  weekStart: weekStart,
                  diaries: diaries,
                  onTap: () => onMonthTap(monthDate),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMonthTile extends StatelessWidget {
  const _MiniMonthTile({
    required this.monthDate,
    required this.selectedDate,
    required this.now,
    required this.showScore,
    required this.weekStart,
    required this.diaries,
    required this.onTap,
  });

  final DateTime monthDate;
  final DateTime selectedDate;
  final DateTime now;
  final bool showScore;
  final WeekStart weekStart;
  final DiaryRepository diaries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isCurrentMonth =
        now.year == monthDate.year && now.month == monthDate.month;
    final isSelectedMonth =
        selectedDate.year == monthDate.year &&
        selectedDate.month == monthDate.month;

    final startWeekday = switch (weekStart) {
      WeekStart.monday => DateTime.monday,
      WeekStart.sunday => DateTime.sunday,
      WeekStart.saturday => DateTime.saturday,
    };
    final leading = (monthDate.weekday - startWeekday + 7) % 7;
    final daysInMonth = DateTime(monthDate.year, monthDate.month + 1, 0).day;
    final rows = ((leading + daysInMonth) / 7).ceil();

    return Material(
      color: isSelectedMonth
          ? colorScheme.surfaceContainerHigh
          : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                monthShort(monthDate),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: isCurrentMonth
                      ? colorScheme.primary
                      : colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var row = 0; row < rows; row++)
                      Row(
                        children: [
                          for (var col = 0; col < 7; col++)
                            Expanded(
                              child: _buildDayDot(
                                context,
                                dayNumber: row * 7 + col - leading + 1,
                                daysInMonth: daysInMonth,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDayDot(
    BuildContext context, {
    required int dayNumber,
    required int daysInMonth,
  }) {
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      return const SizedBox(height: 8);
    }

    final colorScheme = Theme.of(context).colorScheme;
    final day = DateTime(monthDate.year, monthDate.month, dayNumber);
    final isToday = isSameDay(now, day);
    final diary = diaries.getByDate(day);
    final scoreIndex = diary?.score == null
        ? -1
        : Score.getIndex(diary!.score!);

    final Color dotColor;
    final double dotSize;
    if (showScore && scoreIndex != -1) {
      dotColor = Score.colors[scoreIndex];
      dotSize = 6.5;
    } else if (diary != null) {
      dotColor = colorScheme.primary.withValues(alpha: 0.8);
      dotSize = 5.5;
    } else {
      dotColor = colorScheme.onSurfaceVariant.withValues(alpha: 0.18);
      dotSize = 4;
    }

    return Center(
      child: Container(
        width: isToday ? 9.5 : dotSize,
        height: isToday ? 9.5 : dotSize,
        alignment: Alignment.center,
        decoration: isToday
            ? BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: colorScheme.primary, width: 1.5),
              )
            : null,
        child: Container(
          width: isToday ? math.min(dotSize, 5) : dotSize,
          height: isToday ? math.min(dotSize, 5) : dotSize,
          decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
        ),
      ),
    );
  }
}
