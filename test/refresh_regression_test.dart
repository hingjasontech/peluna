import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:peluna/analytics/score_analytics.dart';
import 'package:peluna/config/constant.dart';
import 'package:peluna/data/diary_backup_service.dart';
import 'package:peluna/data/settings_repository.dart';
import 'package:peluna/models/diary_model.dart';
import 'package:peluna/providers/analytics_providers.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/diary_providers.dart';
import 'package:peluna/views/pages/diary_page.dart';
import 'package:peluna/views/widgets/analytics/analytics_format.dart';
import 'package:peluna/views/widgets/analytics/monthly_score_card.dart';
import 'package:peluna/views/widgets/score_menu_widget.dart';
import 'package:peluna/views/widgets/weather_menu_widget.dart';
import 'package:peluna/views/widgets/week_start_menu_widget.dart';
import 'package:peluna/models/week_start.dart';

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

  group('DiaryPage resilience and back behavior', () {
    testWidgets('handles unrecognized weather strings without crashing', (
      tester,
    ) async {
      final day = DateTime(2026, 6, 10);
      await tester.runAsync(() async {
        await hive.put(day, Diary(day, 'Imported entry', 2, 'Snowy', null));
      });

      final container = ProviderContainer(
        overrides: [
          diaryRepositoryProvider.overrideWithValue(hive.repository),
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(hive.settingsBox),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(selectedDateProvider.notifier).select(day);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: DiaryPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Imported entry'), findsOneWidget);
      expect(find.text('+2'), findsOneWidget);
      expect(Weather.iconFor('Snowy'), isNull);
    });

    testWidgets(
      'backing out of an untouched empty day does not create a blank entry',
      (tester) async {
        final day = DateTime(2026, 6, 11);
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Scaffold(
                body: TextButton(
                  onPressed: () => context.push('/diary'),
                  child: const Text('Open'),
                ),
              ),
            ),
            GoRoute(
              path: '/diary',
              builder: (context, state) => const DiaryPage(),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          hive.wrap(
            MaterialApp.router(routerConfig: router),
            overrides: [nowProvider.overrideWithValue(() => day)],
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byType(DiaryPage), findsOneWidget);

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        expect(find.byType(DiaryPage), findsNothing);
        expect(hive.repository.getByDate(day), isNull);
      },
    );

    testWidgets('backing out after editing saves the diary', (tester) async {
      final day = DateTime(2026, 6, 12);
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push('/diary'),
                child: const Text('Open'),
              ),
            ),
          ),
          GoRoute(
            path: '/diary',
            builder: (context, state) => const DiaryPage(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        hive.wrap(
          MaterialApp.router(routerConfig: router),
          overrides: [nowProvider.overrideWithValue(() => day)],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Real entry');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(hive.repository.getByDate(day)?.content, 'Real entry');
    });
  });

  group('Analytics clock and semantic score colors', () {
    test('analyticsTodayProvider derives from nowProvider', () {
      final fixed = DateTime(2026, 8, 15, 22, 45);
      final container = ProviderContainer(
        overrides: [nowProvider.overrideWithValue(() => fixed)],
      );
      addTearDown(container.dispose);

      expect(container.read(analyticsTodayProvider), DateTime(2026, 8, 15));
    });

    testWidgets(
      'MonthlyScoreCard uses semantic score colors, not accent color',
      (tester) async {
        final positiveBucket = MonthlyBucket(
          month: DateTime(2026, 1, 1),
          summary: ScoreSummary(
            start: DateTime(2026, 1, 1),
            end: DateTime(2026, 1, 31),
            totalDays: 31,
            loggedDays: 2,
            missingDays: 29,
            netScore: 3,
            positiveDays: 2,
            distribution: const {2: 1, 1: 1, 0: 0, -1: 0, -2: 0},
          ),
        );
        final negativeBucket = MonthlyBucket(
          month: DateTime(2026, 2, 1),
          summary: ScoreSummary(
            start: DateTime(2026, 2, 1),
            end: DateTime(2026, 2, 28),
            totalDays: 28,
            loggedDays: 1,
            missingDays: 27,
            netScore: -2,
            positiveDays: 0,
            distribution: const {2: 0, 1: 0, 0: 0, -1: 0, -2: 1},
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: Colors.purple),
            ),
            home: Scaffold(
              body: MonthlyScoreCard(buckets: [positiveBucket, negativeBucket]),
            ),
          ),
        );

        final posText = tester.widget<Text>(find.text('+3'));
        final negText = tester.widget<Text>(find.text('-2'));
        expect(posText.style?.color, scoreColor(3));
        expect(negText.style?.color, scoreColor(-2));
      },
    );
  });

  group('DiaryBackupService parseFromJsonString', () {
    test('parses valid backup without mutating repository', () {
      final backup = DiaryBackupService(hive.repository);
      final entries = backup.parseFromJsonString(
        jsonEncode([
          {'date': '2026-05-01T00:00:00.000', 'content': 'Hello', 'score': 1},
        ]),
      );

      expect(entries, hasLength(1));
      expect(entries.first.content, 'Hello');
      expect(hive.repository.isEmpty, isTrue);
    });
  });

  group('Picker dialogs use a single RadioGroup', () {
    testWidgets('ScoreMenuWidget wraps all options in one RadioGroup', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ScoreMenuWidget())),
      );
      expect(find.byType(RadioGroup<int>), findsOneWidget);
      expect(
        find.byType(RadioListTile<int>),
        findsNWidgets(Score.values.length),
      );
    });

    testWidgets('WeatherMenuWidget wraps all options in one RadioGroup', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: WeatherMenuWidget())),
      );
      expect(find.byType(RadioGroup<String>), findsOneWidget);
      expect(
        find.byType(RadioListTile<String>),
        findsNWidgets(Weather.labels.length),
      );
    });

    testWidgets('WeekStartMenuWidget wraps all options in one RadioGroup', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: WeekStartMenuWidget(selected: WeekStart.monday)),
        ),
      );
      expect(find.byType(RadioGroup<WeekStart>), findsOneWidget);
      expect(
        find.byType(RadioListTile<WeekStart>),
        findsNWidgets(WeekStart.values.length),
      );
    });
  });
}
