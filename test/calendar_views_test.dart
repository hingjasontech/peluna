import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:peluna/models/date_format_option.dart';
import 'package:peluna/models/diary_model.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/views/appbar_navbar_scaffold.dart';
import 'package:peluna/views/pages/diary_page.dart';
import 'package:peluna/views/pages/home_page.dart';
import 'package:peluna/views/pages/settings_page.dart';
import 'package:peluna/views/widgets/home_calendar.dart';
import 'package:peluna/views/widgets/settings_section.dart';

import 'support/test_harness.dart';

void main() {
  late HiveTestHarness hive;

  setUpAll(() async {
    hive = await HiveTestHarness.create();
  });

  tearDownAll(() async {
    await hive.dispose();
  });

  setUp(() async {
    await hive.clear();
  });

  final pinnedNow = DateTime(2026, 11, 17);

  GoRouter buildShellRouter() {
    final rootKey = GlobalKey<NavigatorState>();
    return GoRouter(
      navigatorKey: rootKey,
      initialLocation: '/',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) =>
              AppbarNavbarScaffold(navigationShell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/',
                  name: 'home',
                  builder: (_, _) => const HomePage(),
                  routes: [
                    GoRoute(
                      path: 'diary',
                      name: 'diary',
                      parentNavigatorKey: rootKey,
                      builder: (_, _) => const DiaryPage(),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/analytics',
                  builder: (_, _) => const SizedBox.shrink(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/settings',
                  builder: (_, _) => const SettingsPage(),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  testWidgets(
    'Home AppBar shows live date instead of Peluna, taps to Year view, and drag handle toggles Month/Week',
    (tester) async {
      await tester.runAsync(() async {
        // Entry in previous month (Oct 31) should NOT appear while viewing Nov.
        await hive.put(
          DateTime(2026, 10, 31),
          Diary(DateTime(2026, 10, 31), 'Halloween', -2, 'Cold', ['oct']),
        );
        await hive.put(
          pinnedNow,
          Diary(pinnedNow, 'Great Tuesday', 2, 'Balanced', ['daily']),
        );
      });

      final router = buildShellRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        hive.wrap(
          MaterialApp.router(routerConfig: router),
          overrides: [nowProvider.overrideWithValue(() => pinnedNow)],
        ),
      );
      await tester.pumpAndSettle();

      // AppBar shows live Month title instead of 'Peluna'.
      expect(find.text('Peluna'), findsNothing);
      expect(find.text('November 2026'), findsOneWidget);
      // Outside-month score (-2 from Oct 31) must be hidden.
      expect(find.text('-2'), findsNothing);
      expect(
        tester
            .widget<TableCalendar<Diary>>(find.byType(TableCalendar<Diary>))
            .calendarFormat,
        CalendarFormat.month,
      );

      // Swiping UP in the blank space below the calendar collapses Month -> Week.
      await tester.fling(
        find.byKey(homeCalendarSwipeAreaKey),
        const Offset(0, -140),
        600,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TableCalendar<Diary>>(find.byType(TableCalendar<Diary>))
            .calendarFormat,
        CalendarFormat.week,
      );
      expect(find.text('Nov 16 – 22'), findsOneWidget);

      // Swiping DOWN in the blank space expands Week -> Month.
      await tester.fling(
        find.byKey(homeCalendarSwipeAreaKey),
        const Offset(0, 140),
        600,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TableCalendar<Diary>>(find.byType(TableCalendar<Diary>))
            .calendarFormat,
        CalendarFormat.month,
      );

      // Tapping the drag handle still toggles Month <-> Week as well.
      await tester.tap(find.byKey(calendarDragHandleKey));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TableCalendar<Diary>>(find.byType(TableCalendar<Diary>))
            .calendarFormat,
        CalendarFormat.week,
      );
      await tester.tap(find.byKey(calendarDragHandleKey));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TableCalendar<Diary>>(find.byType(TableCalendar<Diary>))
            .calendarFormat,
        CalendarFormat.month,
      );

      // Tapping the AppBar date zooms out to Year view.
      await tester.tap(find.text('November 2026'));
      await tester.pumpAndSettle();
      expect(find.byType(TableCalendar<Diary>), findsNothing);
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('2025'), findsOneWidget);
      expect(find.text('2027'), findsOneWidget);

      // Step to 2025, then back to 2026.
      await tester.tap(find.text('2025'));
      await tester.pumpAndSettle();
      expect(find.text('2025'), findsOneWidget);
      await tester.tap(find.text('2026'));
      await tester.pumpAndSettle();

      // Tap Jul mini-month to open July 2026 in Month view.
      await tester.ensureVisible(find.text('Jul'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jul'));
      await tester.pumpAndSettle();
      expect(find.text('July 2026'), findsOneWidget);
      expect(find.byType(TableCalendar<Diary>), findsOneWidget);

      // Jump-to-today icon appears in the AppBar when browsing another month.
      expect(find.byTooltip('Jump to today'), findsOneWidget);
      await tester.tap(find.byTooltip('Jump to today'));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.byTooltip('Jump to today'), findsNothing);
    },
  );

  group('DateFormatOption setting', () {
    test('defaults to YYYY-MM-DD and formats all presets correctly', () {
      final date = DateTime(2026, 11, 17);
      expect(DateFormatOption.fromName(null), DateFormatOption.iso);
      expect(DateFormatOption.iso.format(date), '2026-11-17');
      expect(DateFormatOption.dmySlash.format(date), '17/11/2026');
      expect(DateFormatOption.mdySlash.format(date), '11/17/2026');
      expect(DateFormatOption.dmyShort.format(date), '17 Nov 2026');
      expect(DateFormatOption.mdyShort.format(date), 'Nov 17, 2026');
    });

    testWidgets('SettingsPage lets user change and persist Date Format', (
      tester,
    ) async {
      await tester.pumpWidget(
        hive.wrap(const MaterialApp(home: Scaffold(body: SettingsPage()))),
      );
      await tester.pump();

      expect(find.text('YYYY-MM-DD'), findsOneWidget);

      await tester.tap(find.text('Date Format'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(RadioListTile<DateFormatOption>, 'DD/MM/YYYY'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();

      expect(hive.settingsBox.get('date_format'), 'dmySlash');
      expect(
        find.descendant(
          of: find.widgetWithText(SettingsTile, 'Date Format'),
          matching: find.text('DD/MM/YYYY'),
        ),
        findsOneWidget,
      );
    });
  });
}
