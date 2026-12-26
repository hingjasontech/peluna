import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:peluna/data/settings_repository.dart';
import 'package:peluna/models/diary_model.dart';
import 'package:peluna/models/week_start.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/settings_providers.dart';
import 'package:peluna/views/pages/analytics_page.dart';
import 'package:peluna/views/pages/home_page.dart';
import 'package:peluna/views/pages/settings_page.dart';
import 'package:peluna/views/widgets/peluna_date_range_picker.dart';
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

  group('WeekStart', () {
    test('falls back to Monday for unknown or missing names', () {
      expect(WeekStart.fromName(null), WeekStart.monday);
      expect(WeekStart.fromName('nonsense'), WeekStart.monday);
    });

    test('round-trips through its name', () {
      for (final start in WeekStart.values) {
        expect(WeekStart.fromName(start.name), start);
      }
    });
  });

  group('SettingsRepository.weekStart', () {
    test('defaults to Monday when nothing is stored', () {
      expect(SettingsRepository(hive.settingsBox).weekStart, WeekStart.monday);
    });

    test('persists the chosen value', () async {
      final repo = SettingsRepository(hive.settingsBox);

      await repo.setWeekStart(WeekStart.monday);

      expect(repo.weekStart, WeekStart.monday);
      expect(hive.settingsBox.get('week_start'), 'monday');
    });
  });

  group('weekStartProvider', () {
    test('select() updates state and writes through to the repository', () {
      final container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(hive.settingsBox),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(weekStartProvider), WeekStart.monday);

      container.read(weekStartProvider.notifier).select(WeekStart.saturday);

      expect(container.read(weekStartProvider), WeekStart.saturday);
      expect(
        SettingsRepository(hive.settingsBox).weekStart,
        WeekStart.saturday,
      );
    });
  });

  group('SettingsPage', () {
    testWidgets('choosing a week start updates the tile and persists it', (
      tester,
    ) async {
      await tester.pumpWidget(
        hive.wrap(const MaterialApp(home: Scaffold(body: SettingsPage()))),
      );
      await tester.pump();

      // Default choice is shown on the tile.
      expect(find.text('Monday'), findsOneWidget);

      await tester.tap(find.text('Start of Week'));
      await tester.pumpAndSettle();

      // All three options are offered.
      expect(find.text('Saturday'), findsOneWidget);
      expect(find.text('Sunday'), findsOneWidget);
      // Monday appears both on the tile and in the open dialog.
      expect(find.text('Monday'), findsNWidgets(2));

      await tester.tap(find.widgetWithText(RadioListTile<WeekStart>, 'Sunday'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();

      expect(hive.settingsBox.get('week_start'), 'sunday');
      expect(find.text('Week starts on Sunday'), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(SettingsTile, 'Start of Week'),
          matching: find.text('Sunday'),
        ),
        findsOneWidget,
      );
    });
  });

  group('HomePage calendar', () {
    testWidgets('defaults to a Monday start', (tester) async {
      await tester.pumpWidget(hive.wrap(const MaterialApp(home: HomePage())));
      await tester.pump();

      final calendar = tester.widget<TableCalendar<Diary>>(
        find.byType(TableCalendar<Diary>),
      );
      expect(calendar.startingDayOfWeek, StartingDayOfWeek.monday);
    });

    testWidgets('uses the stored week start', (tester) async {
      await SettingsRepository(hive.settingsBox).setWeekStart(WeekStart.monday);

      await tester.pumpWidget(hive.wrap(const MaterialApp(home: HomePage())));
      await tester.pump();

      final calendar = tester.widget<TableCalendar<Diary>>(
        find.byType(TableCalendar<Diary>),
      );
      expect(calendar.startingDayOfWeek, StartingDayOfWeek.monday);
    });
  });

  group('Date range picker week start', () {
    List<String> readHeaderOrder(WidgetTester tester) {
      final headers = <({double dx, String text})>[];
      const letters = {'S', 'M', 'T', 'W', 'F'};
      for (final element in find.byType(Text).evaluate()) {
        final widget = element.widget as Text;
        final text = widget.data;
        if (text == null || !letters.contains(text)) continue;
        final box = element.renderObject as RenderBox?;
        if (box == null || !box.hasSize) continue;
        final offset = box.localToGlobal(Offset.zero);
        headers.add((dx: offset.dx, text: text));
      }
      headers.sort((a, b) => a.dx.compareTo(b.dx));
      return headers.map((entry) => entry.text).toList();
    }

    for (final entry in {
      WeekStart.monday: ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
      WeekStart.sunday: ['S', 'M', 'T', 'W', 'T', 'F', 'S'],
      WeekStart.saturday: ['S', 'S', 'M', 'T', 'W', 'T', 'F'],
    }.entries) {
      testWidgets('showPelunaDateRangePicker starts on ${entry.key.label}', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    showPelunaDateRangePicker(
                      context: context,
                      weekStart: entry.key,
                      firstDate: DateTime(2026, 1, 1),
                      lastDate: DateTime(2026, 12, 31),
                      currentDate: DateTime(2026, 12, 26),
                      initialDateRange: DateTimeRange(
                        start: DateTime(2026, 12, 20),
                        end: DateTime(2026, 12, 26),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(readHeaderOrder(tester), entry.value);
      });
    }

    testWidgets(
      'Analytics custom range picker respects Start of Week setting',
      (tester) async {
        final today = DateTime(2026, 12, 26);
        await tester.runAsync(() async {
          await hive.put(
            DateTime(2026, 12, 20),
            Diary(DateTime(2026, 12, 20), 'Good day', 1, 'Balanced', null),
          );
          await SettingsRepository(
            hive.settingsBox,
          ).setWeekStart(WeekStart.monday);
        });

        await tester.pumpWidget(
          hive.wrap(
            const MaterialApp(home: Scaffold(body: AnalyticsPage())),
            overrides: [nowProvider.overrideWithValue(() => today)],
          ),
        );
        await tester.pumpAndSettle();

        // Open the range dropdown and choose Custom.
        await tester.tap(find.byIcon(Icons.arrow_drop_down));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Custom'));
        await tester.tap(find.text('Custom'));
        await tester.pumpAndSettle();

        expect(readHeaderOrder(tester), ['M', 'T', 'W', 'T', 'F', 'S', 'S']);
      },
    );
  });
}
