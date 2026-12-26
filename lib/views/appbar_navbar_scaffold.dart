import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:peluna/models/calendar_view_mode.dart';
import 'package:peluna/models/week_start.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/diary_providers.dart';
import 'package:peluna/providers/settings_providers.dart';
import 'package:peluna/utils/utils.dart';
import 'package:peluna/views/widgets/analytics/analytics_format.dart';
import 'package:peluna/views/widgets/app_bar_widget.dart';
import 'package:peluna/views/widgets/nav_bar_widget.dart';
import 'package:peluna/views/widgets/score_visibility_toggle.dart';

class AppbarNavbarScaffold extends ConsumerWidget {
  const AppbarNavbarScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = navigationShell.currentIndex;

    if (index != 0) {
      final title = index == 1 ? 'Analytics' : 'Settings';
      return Scaffold(
        appBar: AppBarWidget(title: Text(title)),
        bottomNavigationBar: NavbarWidget(navigationShell: navigationShell),
        body: navigationShell,
      );
    }

    final viewMode = ref.watch(calendarViewModeProvider);
    final focusedDay = ref.watch(focusedDateProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final weekStart = ref.watch(weekStartProvider);
    final today = dateOnly(ref.watch(nowProvider)());

    final isOnToday = _isShowingToday(
      viewMode: viewMode,
      focusedDay: focusedDay,
      selectedDate: selectedDate,
      today: today,
      weekStart: weekStart,
    );

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 12,
        title: _HomeDateTitle(
          label: _homeHeaderLabel(
            viewMode: viewMode,
            focusedDay: focusedDay,
            today: today,
            weekStart: weekStart,
          ),
          isYearView: viewMode == CalendarViewMode.year,
          onTap: () {
            final next = viewMode == CalendarViewMode.year
                ? CalendarViewMode.month
                : CalendarViewMode.year;
            ref.read(calendarViewModeProvider.notifier).select(next);
          },
        ),
        actions: [
          if (!isOnToday)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.today_outlined),
              tooltip: 'Jump to today',
              onPressed: () {
                ref.read(focusedDateProvider.notifier).focus(today);
                ref.read(selectedDateProvider.notifier).select(today);
              },
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.search),
            tooltip: 'Search diaries',
            onPressed: () => context.pushNamed('search'),
          ),
          const ScoreVisibilityToggle(),
        ],
      ),
      bottomNavigationBar: NavbarWidget(navigationShell: navigationShell),
      body: navigationShell,
    );
  }
}

class _HomeDateTitle extends StatelessWidget {
  const _HomeDateTitle({
    required this.label,
    required this.isYearView,
    required this.onTap,
  });

  final String label;
  final bool isYearView;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              isYearView ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

int _startWeekday(WeekStart weekStart) => switch (weekStart) {
  WeekStart.monday => DateTime.monday,
  WeekStart.sunday => DateTime.sunday,
  WeekStart.saturday => DateTime.saturday,
};

DateTime _startOfWeek(DateTime date, WeekStart weekStart) {
  final day = dateOnly(date);
  final offset = (day.weekday - _startWeekday(weekStart) + 7) % 7;
  return addDays(day, -offset);
}

bool _isShowingToday({
  required CalendarViewMode viewMode,
  required DateTime focusedDay,
  required DateTime selectedDate,
  required DateTime today,
  required WeekStart weekStart,
}) {
  final focused = dateOnly(focusedDay);
  final selected = dateOnly(selectedDate);
  return switch (viewMode) {
    CalendarViewMode.week =>
      _startOfWeek(focused, weekStart) == _startOfWeek(today, weekStart) &&
          selected == today,
    CalendarViewMode.month =>
      focused.year == today.year &&
          focused.month == today.month &&
          selected == today,
    CalendarViewMode.year => focused.year == today.year,
  };
}

String _homeHeaderLabel({
  required CalendarViewMode viewMode,
  required DateTime focusedDay,
  required DateTime today,
  required WeekStart weekStart,
}) {
  return switch (viewMode) {
    CalendarViewMode.year => '${focusedDay.year}',
    CalendarViewMode.month => '${monthLong(focusedDay)} ${focusedDay.year}',
    CalendarViewMode.week => () {
      final start = _startOfWeek(focusedDay, weekStart);
      final end = addDays(start, 6);
      final yearSuffix = end.year == today.year ? '' : ', ${end.year}';
      if (start.month != end.month) {
        return '${shortDate(start)} – ${shortDate(end)}$yearSuffix';
      }
      return '${monthShort(start)} ${start.day} – ${end.day}$yearSuffix';
    }(),
  };
}
