import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:peluna/models/diary_model.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/search/diary_search.dart';
import 'package:peluna/views/appbar_navbar_scaffold.dart';
import 'package:peluna/views/pages/diary_page.dart';
import 'package:peluna/views/pages/home_page.dart';
import 'package:peluna/views/pages/search_page.dart';

import 'support/test_harness.dart';

void main() {
  final sampleDiaries = [
    Diary(
      DateTime(2026, 5, 1),
      'Morning coffee and a quiet walk by the lake.',
      2,
      'Balanced',
      ['morning', 'coffee'],
    ),
    Diary(
      DateTime(2026, 5, 3),
      'Long debugging session at work, very tired.',
      -1,
      'Hot',
      ['Work', 'coding'],
    ),
    Diary(
      DateTime(2026, 5, 5),
      'Rainy afternoon reading a book with warm tea.',
      1,
      'Cold',
      ['reading', 'coffee'],
    ),
    Diary(
      DateTime(2026, 5, 10),
      'Quick note without any score yet.',
      null,
      null,
      ['note'],
    ),
  ];

  group('searchDiaries engine', () {
    test('searches across content and tags with multi-word AND matching', () {
      final results = searchDiaries(
        sampleDiaries,
        const DiarySearchQuery(text: 'coffee lake'),
      );

      expect(results, hasLength(1));
      expect(results.first.diary.date, DateTime(2026, 5, 1));
    });

    test('supports #tag syntax and scope filtering', () {
      final tagOnly = searchDiaries(
        sampleDiaries,
        const DiarySearchQuery(text: '#coffee', scope: DiarySearchScope.tags),
      );
      expect(tagOnly.map((r) => r.diary.date), [
        DateTime(2026, 5, 5),
        DateTime(2026, 5, 1),
      ]);

      final contentOnly = searchDiaries(
        sampleDiaries,
        const DiarySearchQuery(text: 'coffee', scope: DiarySearchScope.content),
      );
      expect(contentOnly.map((r) => r.diary.date), [DateTime(2026, 5, 1)]);
    });

    test('filters by score, unscored, weather, tags, and date range', () {
      final highOrUnscored = searchDiaries(
        sampleDiaries,
        const DiarySearchQuery(scores: {2}, includeUnscored: true),
      );
      expect(highOrUnscored.map((r) => r.diary.date), [
        DateTime(2026, 5, 10),
        DateTime(2026, 5, 1),
      ]);

      final coldWithCoffeeTag = searchDiaries(
        sampleDiaries,
        const DiarySearchQuery(weathers: {'Cold'}, tags: {'COFFEE'}),
      );
      expect(coldWithCoffeeTag.map((r) => r.diary.date), [
        DateTime(2026, 5, 5),
      ]);

      final range = searchDiaries(
        sampleDiaries,
        DiarySearchQuery(
          startDate: DateTime(2026, 5, 2),
          endDate: DateTime(2026, 5, 5),
        ),
      );
      expect(range.map((r) => r.diary.date), [
        DateTime(2026, 5, 5),
        DateTime(2026, 5, 3),
      ]);
    });

    test('sorts by oldest, highest score, lowest score, and relevance', () {
      final oldest = searchDiaries(
        sampleDiaries,
        const DiarySearchQuery(sort: DiarySearchSort.oldest),
      );
      expect(oldest.first.diary.date, DateTime(2026, 5, 1));
      expect(oldest.last.diary.date, DateTime(2026, 5, 10));

      final highest = searchDiaries(
        sampleDiaries,
        const DiarySearchQuery(sort: DiarySearchSort.highestScore),
      );
      // Unscored entry always sorts last.
      expect(highest.map((r) => r.diary.score), [2, 1, -1, null]);

      final lowest = searchDiaries(
        sampleDiaries,
        const DiarySearchQuery(sort: DiarySearchSort.lowestScore),
      );
      expect(lowest.map((r) => r.diary.score), [-1, 1, 2, null]);
    });
  });

  group('SearchPage UI and Home entry point', () {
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

    GoRouter buildRouter() {
      final rootKey = GlobalKey<NavigatorState>();
      return GoRouter(
        navigatorKey: rootKey,
        initialLocation: '/',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) =>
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
                        path: 'search',
                        name: 'search',
                        parentNavigatorKey: rootKey,
                        builder: (_, _) => const SearchPage(),
                      ),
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
                    builder: (_, _) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
    }

    testWidgets(
      'Home puts Search left of Hide icon, opens SearchPage, filters by quick #tag & filters sheet, and opens diary',
      (tester) async {
        final today = DateTime(2026, 5, 10);
        await tester.runAsync(() async {
          for (final diary in sampleDiaries) {
            await hive.put(diary.date, diary);
          }
        });

        final router = buildRouter();
        addTearDown(router.dispose);

        await tester.pumpWidget(
          hive.wrap(
            MaterialApp.router(routerConfig: router),
            overrides: [nowProvider.overrideWithValue(() => today)],
          ),
        );
        await tester.pumpAndSettle();

        // Verify Search icon sits to the LEFT of the hide/show eye icon.
        final searchButton = find.byTooltip('Search diaries');
        final eyeButton = find.byIcon(Icons.visibility);
        expect(searchButton, findsOneWidget);
        expect(eyeButton, findsOneWidget);
        expect(
          tester.getTopLeft(searchButton).dx,
          lessThan(tester.getTopLeft(eyeButton).dx),
        );

        await tester.tap(searchButton);
        await tester.pumpAndSettle();

        expect(find.byType(SearchPage), findsOneWidget);
        expect(find.text('4 diaries'), findsOneWidget);
        // Default date format is YYYY-MM-DD.
        expect(find.text('2026-05-03'), findsOneWidget);

        // Open dedicated searchable # Tags picker next to Filters.
        await tester.tap(find.widgetWithText(ActionChip, 'Tags'));
        await tester.pumpAndSettle();

        // Filter tags live inside the sheet and verify usage count badge.
        final tagSearchField = find.widgetWithText(TextField, 'Search tags...');
        expect(tagSearchField, findsOneWidget);
        await tester.enterText(tagSearchField, 'cof');
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(CheckboxListTile, '#coffee'),
          findsOneWidget,
        );
        expect(find.widgetWithText(CheckboxListTile, '#coding'), findsNothing);

        await tester.tap(find.widgetWithText(CheckboxListTile, '#coffee'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show 2 results'));
        await tester.pumpAndSettle();

        expect(find.text('2 matches'), findsOneWidget);
        expect(find.text('2026-05-05'), findsOneWidget);
        expect(find.text('2026-05-01'), findsOneWidget);

        // Clear active tag chip.
        await tester.tap(find.text('Clear all'));
        await tester.pumpAndSettle();
        expect(find.text('4 diaries'), findsOneWidget);

        // Search by keyword.
        await tester.enterText(find.byType(TextField).first, 'debugging');
        await tester.pumpAndSettle();
        expect(find.text('1 match'), findsOneWidget);
        expect(find.text('2026-05-03'), findsOneWidget);

        // Clear search and open Filter sheet to filter by weather = Cold.
        await tester.tap(find.byTooltip('Clear search'));
        await tester.pumpAndSettle();
        expect(find.text('4 diaries'), findsOneWidget);

        await tester.tap(find.text('Filters'));
        await tester.pumpAndSettle();
        // Filters sheet stays focused on Score, Weather, and Date range only.
        expect(find.text('Search in'), findsNothing);
        expect(find.text('Choose tags'), findsNothing);
        await tester.tap(find.widgetWithText(FilterChip, 'Cold'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show 1 result'));
        await tester.pumpAndSettle();

        expect(find.text('1 match'), findsOneWidget);
        expect(find.text('2026-05-05'), findsOneWidget);

        // Tap the result to open DiaryPage on 2026-05-05.
        await tester.tap(find.text('2026-05-05'));
        await tester.pumpAndSettle();

        expect(find.byType(DiaryPage), findsOneWidget);
        expect(find.text('2026-05-05'), findsOneWidget);
      },
    );

    testWidgets('Filters sheet Reset keeps selected tags intact', (
      tester,
    ) async {
      final today = DateTime(2026, 5, 10);
      await tester.runAsync(() async {
        for (final diary in sampleDiaries) {
          await hive.put(diary.date, diary);
        }
      });

      await tester.pumpWidget(
        hive.wrap(
          const MaterialApp(home: SearchPage()),
          overrides: [nowProvider.overrideWithValue(() => today)],
        ),
      );
      await tester.pumpAndSettle();

      // Pick #coffee from the dedicated Tags button.
      await tester.tap(find.widgetWithText(ActionChip, 'Tags'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, '#coffee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show 2 results'));
      await tester.pumpAndSettle();
      expect(find.text('2 matches'), findsOneWidget);

      // Add a Weather filter in Filters, then tap Reset inside Filters.
      await tester.tap(find.widgetWithText(ActionChip, 'Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Reset'), findsNothing);
      await tester.tap(find.widgetWithText(FilterChip, 'Cold'));
      await tester.pumpAndSettle();
      expect(find.text('Show 1 result'), findsOneWidget);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      // Cold is cleared, #coffee remains selected (2 results).
      expect(find.text('Show 2 results'), findsOneWidget);
    });
  });
}
