import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:peluna/config/themes/app_themes.dart';
import 'package:peluna/data/settings_repository.dart';
import 'package:peluna/models/theme_settings.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/theme_providers.dart';
import 'package:peluna/views/pages/settings_page.dart';
import 'package:peluna/views/pages/theme_customize_page.dart';
import 'package:peluna/views/pages/theme_page.dart';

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

  test('every theme builds both brightnesses with a flat app bar', () {
    for (final spec in AppThemes.all) {
      for (final brightness in Brightness.values) {
        final theme = spec.build(brightness, spec.defaultOptions);
        expect(theme.brightness, brightness, reason: spec.id);
        expect(theme.appBarTheme.centerTitle, isFalse, reason: spec.id);
        expect(
          theme.appBarTheme.backgroundColor,
          theme.scaffoldBackgroundColor,
          reason: spec.id,
        );
        expect(
          theme.appBarTheme.surfaceTintColor,
          Colors.transparent,
          reason: spec.id,
        );
        expect(
          theme.appBarTheme.scrolledUnderElevation,
          0,
          reason: spec.id,
        );
        expect(
          theme.colorScheme.primary,
          isNot(theme.colorScheme.surface),
          reason: spec.id,
        );
      }
    }
  });

  test('unknown theme ids fall back to Material', () {
    expect(AppThemes.byId('does-not-exist').id, AppThemes.defaultId);
    expect(AppThemes.byId(null).id, AppThemes.defaultId);
  });

  test('theme settings normalize unknown values and keep overrides', () {
    const settings = ThemeSettings(
      themeId: 'catppuccin',
      overrides: {
        'catppuccin': {'accent': 'nope', 'darkFlavor': 'macchiato'},
      },
    );
    final spec = AppThemes.byId('catppuccin');

    expect(settings.optionsFor(spec), {
      'accent': 'mauve',
      'darkFlavor': 'macchiato',
    });
    expect(settings.isCustomized(spec), isTrue);
    expect(settings.resetTheme('catppuccin').isCustomized(spec), isFalse);
  });

  test('theme settings persist in the settings box', () async {
    final repository = SettingsRepository(hive.settingsBox);
    await repository.setThemeMode(ThemeMode.dark);
    await repository.saveThemeSettings(
      const ThemeSettings(
        themeId: 'nord',
        overrides: {
          'nord': {'accent': 'green'},
        },
      ),
    );

    final reloaded = SettingsRepository(hive.settingsBox);
    expect(reloaded.themeMode, ThemeMode.dark);
    expect(reloaded.themeSettings.themeId, 'nord');
    expect(
      reloaded.themeSettings.optionsFor(AppThemes.byId('nord'))['accent'],
      'green',
    );
  });

  test('theme providers write through to the repository', () async {
    final container = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(
          SettingsRepository(hive.settingsBox),
        ),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.system);
    await container.read(themeModeProvider.notifier).select(ThemeMode.light);
    expect(SettingsRepository(hive.settingsBox).themeMode, ThemeMode.light);

    final notifier = container.read(themeSettingsProvider.notifier);
    await notifier.selectTheme('catppuccin');
    await notifier.setOption('catppuccin', 'accent', 'peach');

    var saved = SettingsRepository(hive.settingsBox).themeSettings;
    expect(saved.themeId, 'catppuccin');
    expect(saved.optionsFor(AppThemes.byId('catppuccin'))['accent'], 'peach');
    expect(saved.isCustomized(AppThemes.byId('catppuccin')), isTrue);

    await notifier.resetTheme('catppuccin');
    saved = SettingsRepository(hive.settingsBox).themeSettings;
    expect(saved.isCustomized(AppThemes.byId('catppuccin')), isFalse);
  });

  testWidgets('theme mode selection persists', (tester) async {
    await tester.pumpWidget(
      hive.wrap(const MaterialApp(home: Scaffold(body: SettingsPage()))),
    );
    await tester.pump();

    expect(find.text('Follow system'), findsOneWidget);

    await tester.tap(find.text('Theme Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(SettingsRepository(hive.settingsBox).themeMode, ThemeMode.dark);
    expect(find.text('Dark'), findsOneWidget);
  });

  testWidgets('theme page applies a theme', (tester) async {
    await tester.pumpWidget(hive.wrap(const MaterialApp(home: ThemePage())));
    await tester.pump();

    expect(find.text('Material'), findsOneWidget);
    expect(find.text('Catppuccin'), findsOneWidget);
    expect(find.text('Nord'), findsOneWidget);
    expect(find.byType(Radio<String>), findsNWidgets(3));
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      'material',
    );

    await tester.tap(find.byType(Radio<String>).at(1));
    await tester.pumpAndSettle();

    expect(
      SettingsRepository(hive.settingsBox).themeSettings.themeId,
      'catppuccin',
    );
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      'catppuccin',
    );

    await tester.tap(find.text('Material'));
    await tester.pumpAndSettle();

    expect(
      SettingsRepository(hive.settingsBox).themeSettings.themeId,
      'material',
    );
  });

  testWidgets('customizing a theme persists and reset restores defaults', (
    tester,
  ) async {
    await tester.pumpWidget(
      hive.wrap(
        const MaterialApp(home: ThemeCustomizePage(themeId: 'catppuccin')),
      ),
    );
    await tester.pump();

    expect(find.text('Preview'), findsNothing);

    final peach = find.text('Peach');
    await tester.ensureVisible(peach);
    await tester.pumpAndSettle();
    await tester.tap(peach);
    await tester.pump();

    final spec = AppThemes.byId('catppuccin');
    var saved = SettingsRepository(hive.settingsBox).themeSettings;
    expect(saved.optionsFor(spec)['accent'], 'peach');

    final resetTile = find.text('Reset Catppuccin to defaults');
    await tester.ensureVisible(resetTile);
    await tester.pumpAndSettle();
    await tester.tap(resetTile);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
    await tester.pumpAndSettle();

    saved = SettingsRepository(hive.settingsBox).themeSettings;
    expect(saved.isCustomized(spec), isFalse);
  });
}
