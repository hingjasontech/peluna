import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

import 'package:peluna/analytics/score_analytics.dart';
import 'package:peluna/app.dart';
import 'package:peluna/config/hive/hive_adapters.dart';
import 'package:peluna/config/router.dart';
import 'package:peluna/data/diary_repository.dart';
import 'package:peluna/data/settings_repository.dart';
import 'package:peluna/models/diary_model.dart';
import 'package:peluna/models/security_settings.dart';
import 'package:peluna/providers/analytics_providers.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/security_providers.dart';
import 'package:peluna/providers/theme_providers.dart';
import 'package:peluna/security/credential_hasher.dart';
import 'package:peluna/utils/utils.dart';
import 'package:peluna/views/pages/settings_page.dart';

/// Logical size of the phone viewport each screenshot is rendered at.
const Size _screenSize = Size(390, 844);

/// Rendered at 1.5x so the gallery stays sharp on high-DPI screens.
const double _pixelRatio = 1.5;

const int _columns = 4;
const double _padding = 32;
const double _gap = 32;
const double _screenRadius = 20;
const Color _background = Color(0xFF0B0B0F);

/// The composed README image and the per-screen assets share this directory.
const String _outputDir = '_gallery';
const String _screensDir = '$_outputDir/screens';

/// Long enough for a snackbar to finish showing and animating out, so it never
/// covers the control the next step taps.
const Duration _snackBarWait = Duration(seconds: 4);

/// The categories the site and README use to group the gallery.
typedef _GalleryCategory = ({String id, String label});

const List<_GalleryCategory> _galleryCategories = [
  (id: 'diary', label: 'Diary'),
  (id: 'analytics', label: 'Analytics'),
  (id: 'settings', label: 'Settings'),
];

/// The app themes and brightnesses the website can preview.
const List<({String id, String label})> _galleryThemes = [
  (id: 'material', label: 'Material'),
  (id: 'catppuccin', label: 'Catppuccin'),
  (id: 'nord', label: 'Nord'),
];

const List<ThemeMode> _galleryModes = [ThemeMode.light, ThemeMode.dark];

/// Screens whose captures are repeated for every theme and brightness. The
/// settings screens stay on the default Material dark theme because the site
/// gallery intentionally hides them.
const Set<String> _themedScreenIds = {
  'home',
  'home-scores-hidden',
  'diary',
  'score-picker',
  'weather-picker',
  'tags',
  'analytics',
  'analytics-28-days',
  'analytics-calendar',
};

/// Canonical order, titles, and categories for the gallery and manifest.
const List<({String id, String title, String category})> _screenDefinitions = [
  (id: 'app-lock', title: 'App lock', category: 'settings'),
  (id: 'home', title: 'Home calendar', category: 'diary'),
  (id: 'home-scores-hidden', title: 'Scores hidden', category: 'diary'),
  (id: 'diary', title: 'Diary editor', category: 'diary'),
  (id: 'score-picker', title: 'Score picker', category: 'diary'),
  (id: 'weather-picker', title: 'Weather picker', category: 'diary'),
  (id: 'tags', title: 'Tags editor', category: 'diary'),
  (id: 'settings', title: 'Settings', category: 'settings'),
  (id: 'week-start', title: 'Start of week', category: 'settings'),
  (id: 'themes', title: 'Theme picker', category: 'settings'),
  (id: 'theme-customize', title: 'Theme customization', category: 'settings'),
  (id: 'security', title: 'Security settings', category: 'settings'),
  (id: 'analytics', title: 'Analytics', category: 'analytics'),
  (id: 'analytics-28-days', title: '28-day range', category: 'analytics'),
  (
    id: 'analytics-calendar',
    title: 'Analytics calendar',
    category: 'analytics',
  ),
];

void main() {
  testWidgets('generates the README gallery and themed landing screens', (
    tester,
  ) async {
    await tester.runAsync(_loadSdkFonts);

    final previousPlatform = debugDefaultTargetPlatformOverride;
    final previousDisableShadows = debugDisableShadows;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    // Widget tests paint shadows as solid black by default, which leaves a
    // black halo around elevated widgets such as the FAB.
    debugDisableShadows = false;

    tester.view.physicalSize = _screenSize * _pixelRatio;
    tester.view.devicePixelRatio = _pixelRatio;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

    Box<Diary>? diaryBox;
    Box? settingsBox;
    final themedImages = <String, Map<String, ui.Image>>{};
    final settingsImages = <String, ui.Image>{};

    try {
      await tester.runAsync(() async {
        Hive.registerAdapter(DiaryAdapter());
        diaryBox = await Hive.openBox<Diary>('diaries', bytes: Uint8List(0));
        settingsBox = await Hive.openBox('settings', bytes: Uint8List(0));
        await _seedSampleData(diaryBox!);
        await _seedAppLock(SettingsRepository(settingsBox!));
      });

      final captureKey = GlobalKey();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            diaryRepositoryProvider.overrideWithValue(
              DiaryRepository(diaryBox!),
            ),
            settingsRepositoryProvider.overrideWithValue(
              SettingsRepository(settingsBox!),
            ),
            credentialHasherProvider.overrideWithValue(const _GalleryHasher()),
          ],
          child: RepaintBoundary(key: captureKey, child: const Peluna()),
        ),
      );
      await tester.pumpAndSettle();

      Future<ui.Image> capture(String label) async {
        final image = await tester.runAsync(() async {
          final boundary =
              captureKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          return boundary.toImage(pixelRatio: _pixelRatio);
        });
        if (image == null) {
          throw StateError('Could not capture $label.');
        }
        return image;
      }

      Future<void> snapInto(Map<String, ui.Image> target, String id) async {
        target[id] = await capture(id);
      }

      // App lock: the app starts locked, so the first screen is the PIN pad.
      await snapInto(settingsImages, 'app-lock');
      for (final digit in ['1', '2', '3', '4']) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Peluna)),
      );

      Future<void> selectTheme(String themeId, ThemeMode mode) async {
        await tester.runAsync(() async {
          await container
              .read(themeSettingsProvider.notifier)
              .selectTheme(themeId);
          await container.read(themeModeProvider.notifier).select(mode);
        });
        await tester.pumpAndSettle();
      }

      // Capture the diary and analytics screens for every theme and
      // brightness. The site swaps the gallery to the selected preview.
      Future<void> captureThemedScreens(Map<String, ui.Image> target) async {
        router.go('/');
        await tester.pumpAndSettle();
        await snapInto(target, 'home');

        // Home: score circles hidden with the eye button.
        await tester.tap(find.byIcon(Icons.visibility));
        await tester.pumpAndSettle();
        await tester.pump(_snackBarWait);
        await tester.pumpAndSettle();
        await snapInto(target, 'home-scores-hidden');

        await tester.tap(find.byIcon(Icons.visibility_off));
        await tester.pumpAndSettle();
        await tester.pump(_snackBarWait);
        await tester.pumpAndSettle();

        // Diary editor for today.
        await tester.tap(find.byIcon(Icons.add));
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await snapInto(target, 'diary');

        // Score picker.
        await tester.tap(find.byIcon(Icons.score));
        await tester.pumpAndSettle();
        await snapInto(target, 'score-picker');
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Weather picker.
        await tester.tap(find.byIcon(Icons.sunny));
        await tester.pumpAndSettle();
        await snapInto(target, 'weather-picker');
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Tags editor.
        await tester.tap(find.byIcon(Icons.tag));
        await tester.pumpAndSettle();
        await snapInto(target, 'tags');

        // Back to the diary, then home.
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await tester.pump(_snackBarWait);
        await tester.pumpAndSettle();

        // Analytics: lifetime summary, then a trailing range. The range
        // provider is global, so reset it before each themed capture.
        container
            .read(analyticsRangeProvider.notifier)
            .selectPeriod(AnalyticsRangeType.lifetime);
        router.go('/analytics');
        await tester.pumpAndSettle();
        await snapInto(target, 'analytics');

        await tester.tap(find.text('Lifetime'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('28D'));
        await tester.pumpAndSettle();
        await snapInto(target, 'analytics-28-days');

        // Analytics: calendar and score mix below the fold.
        await tester.drag(find.byType(ListView).first, const Offset(0, -760));
        await tester.pumpAndSettle();
        await snapInto(target, 'analytics-calendar');

        router.go('/');
        await tester.pumpAndSettle();
      }

      for (final theme in _galleryThemes) {
        for (final mode in _galleryModes) {
          final key = '${theme.id}-${mode.name}';
          final target = themedImages.putIfAbsent(
            key,
            () => <String, ui.Image>{},
          );
          await selectTheme(theme.id, mode);
          await captureThemedScreens(target);
        }
      }

      // Settings screens stay on the default Material dark theme.
      await selectTheme('material', ThemeMode.dark);
      router.go('/settings');
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/github_mark.png'),
          tester.element(find.byType(SettingsPage)),
        ),
      );
      await tester.pumpAndSettle();
      await snapInto(settingsImages, 'settings');

      // Start of Week picker.
      await tester.tap(find.text('Start of Week'));
      await tester.pumpAndSettle();
      await snapInto(settingsImages, 'week-start');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Theme picker, one theme's customization, and the security settings.
      router.go('/settings/theme');
      await tester.pumpAndSettle();
      await snapInto(settingsImages, 'themes');

      router.go('/settings/theme/catppuccin');
      await tester.pumpAndSettle();
      await snapInto(settingsImages, 'theme-customize');

      router.go('/settings/security');
      await tester.pumpAndSettle();
      await snapInto(settingsImages, 'security');

      final defaultImages = <String, ui.Image>{
        ...themedImages['material-dark']!,
        ...settingsImages,
      };

      await tester.runAsync(() => _writeGallery(defaultImages, themedImages));
    } finally {
      for (final images in themedImages.values) {
        for (final image in images.values) {
          image.dispose();
        }
      }
      for (final image in settingsImages.values) {
        image.dispose();
      }
      await tester.runAsync(() async {
        await diaryBox?.close();
        await settingsBox?.close();
      });
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      debugDisableShadows = previousDisableShadows;
      debugDefaultTargetPlatformOverride = previousPlatform;
    }
  });
}

/// Seeds a seven-day diary streak ending today, with a believable mix of
/// scores, weather, tags and entries.
Future<void> _seedSampleData(Box<Diary> box) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  const samples =
      <({int score, String weather, String text, List<String> tags})>[
        (
          score: 2,
          weather: 'Hot',
          text: 'Morning coffee on the balcony before starting the day.',
          tags: ['morning', 'coffee'],
        ),
        (
          score: 1,
          weather: 'Balanced',
          text: 'Steady progress at work and a brisk evening walk.',
          tags: ['work', 'walk'],
        ),
        (
          score: 0,
          weather: 'Cold',
          text: 'Rainy afternoon spent reading by the window.',
          tags: ['reading', 'rain'],
        ),
        (
          score: -1,
          weather: 'Cold',
          text: 'Long day of meetings. Ready for an early night.',
          tags: ['work', 'rest'],
        ),
        (
          score: 2,
          weather: 'Balanced',
          text: 'Great gym session and cooked dinner from scratch.',
          tags: ['workout', 'cooking'],
        ),
        (
          score: -2,
          weather: 'Hot',
          text: 'Felt completely burnt out today. Taking tomorrow slow.',
          tags: ['burnout', 'rest'],
        ),
        (
          score: 1,
          weather: 'Balanced',
          text: 'Cleaned up the desk and sketched out weekend plans.',
          tags: ['focus', 'flutter'],
        ),
      ];

  // Consecutive days ending today, so the calendar reads as a streak instead
  // of scattered score circles.
  const streakLength = 7;
  for (var offset = streakLength - 1; offset >= 0; offset--) {
    final date = DateTime(today.year, today.month, today.day - offset);
    final sample = samples[offset % samples.length];
    await box.put(
      dateToString(date),
      Diary(date, sample.text, sample.score, sample.weather, sample.tags),
    );
  }

  await box.put(
    dateToString(today),
    Diary(today, 'why are you reading this?', 2, 'Balanced', [
      'peluna',
      'journal',
      'grateful',
    ]),
  );
}

/// Seeds an app lock so the gallery can show the unlock screen first.
///
/// The real PBKDF2 hasher is replaced by [_GalleryHasher] for the screenshots;
/// only the UI matters here.
Future<void> _seedAppLock(SettingsRepository settings) async {
  await settings.setLockEnabled(true);
  await settings.setLockMethod(LockMethod.pin);
  await settings.setLockSecret('gallery:1234');
  await settings.setLockPinLength(4);
  await settings.setAutoLockSeconds(30);
}

class _GalleryHasher implements CredentialHasher {
  const _GalleryHasher();

  @override
  Future<String> hash(String credential) async => 'gallery:$credential';

  @override
  Future<bool> verify(String credential, String encoded) async =>
      encoded == 'gallery:$credential';
}

/// Lays the screenshots out in a grid on a single background image.
Future<ui.Image> _composeGallery(List<ui.Image> screenshots) async {
  final screenWidth = screenshots.first.width;
  final screenHeight = screenshots.first.height;
  final rows = (screenshots.length / _columns).ceil();

  final width = (_padding * 2 + _columns * screenWidth + (_columns - 1) * _gap)
      .round();
  final height = (_padding * 2 + rows * screenHeight + (rows - 1) * _gap)
      .round();

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = _background,
  );

  final borderPaint = Paint()
    ..color = const Color(0x33FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  for (var i = 0; i < screenshots.length; i++) {
    final column = i % _columns;
    final row = i ~/ _columns;
    final left = _padding + column * (screenWidth + _gap);
    final top = _padding + row * (screenHeight + _gap);
    final rect = Rect.fromLTWH(
      left,
      top,
      screenWidth.toDouble(),
      screenHeight.toDouble(),
    );
    final rounded = RRect.fromRectAndRadius(
      rect,
      const Radius.circular(_screenRadius),
    );

    canvas.save();
    canvas.clipRRect(rounded);
    canvas.drawImage(screenshots[i], Offset(left, top), Paint());
    canvas.restore();
    canvas.drawRRect(rounded, borderPaint);
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}

/// Writes the composed grid, one PNG per screen, one PNG per themed screen, and
/// a manifest the landing page can use to place screens without hard-coding the
/// order.
Future<void> _writeGallery(
  Map<String, ui.Image> defaultImages,
  Map<String, Map<String, ui.Image>> themedImages,
) async {
  final screensDir = Directory(_screensDir);
  screensDir.createSync(recursive: true);

  final themesDir = Directory('$_outputDir/themes');
  if (themesDir.existsSync()) {
    themesDir.deleteSync(recursive: true);
  }
  themesDir.createSync(recursive: true);

  final categoryIds = {for (final category in _galleryCategories) category.id};
  final categoryOrder = {
    for (var index = 0; index < _galleryCategories.length; index++)
      _galleryCategories[index].id: index,
  };
  for (final screen in _screenDefinitions) {
    if (!categoryIds.contains(screen.category)) {
      throw StateError(
        'Unknown gallery category "${screen.category}" for ${screen.id}.',
      );
    }
  }

  // The manifest is the site's source of truth, so keep it grouped by category
  // while preserving the definition order inside each category.
  final definitionOrder = {
    for (var index = 0; index < _screenDefinitions.length; index++)
      _screenDefinitions[index].id: index,
  };
  final orderedScreens = [..._screenDefinitions]
    ..sort((a, b) {
      final byCategory =
          (categoryOrder[a.category] ?? _galleryCategories.length) -
          (categoryOrder[b.category] ?? _galleryCategories.length);
      if (byCategory != 0) return byCategory;
      return (definitionOrder[a.id] ?? 0) - (definitionOrder[b.id] ?? 0);
    });

  final screenEntries = <Map<String, Object?>>[];
  for (final screen in orderedScreens) {
    final image = defaultImages[screen.id];
    if (image == null) {
      throw StateError('Missing default capture for ${screen.id}.');
    }

    final bytes = await _encodePng(image);
    await File('$_screensDir/${screen.id}.png').writeAsBytes(bytes);

    final variants = <String, String>{};
    if (_themedScreenIds.contains(screen.id)) {
      for (final theme in _galleryThemes) {
        for (final mode in _galleryModes) {
          final key = '${theme.id}-${mode.name}';
          final variant = themedImages[key]?[screen.id];
          if (variant == null) {
            throw StateError('Missing $key capture for ${screen.id}.');
          }
          final file = 'themes/$key/${screen.id}.png';
          final output = File('$_outputDir/$file');
          output.parent.createSync(recursive: true);
          await output.writeAsBytes(await _encodePng(variant));
          variants[key] = file;
        }
      }
    }

    screenEntries.add({
      'id': screen.id,
      'title': screen.title,
      'category': screen.category,
      'file': 'screens/${screen.id}.png',
      'width': image.width,
      'height': image.height,
      'sha256': sha256.convert(bytes).toString(),
      if (variants.isNotEmpty) 'variants': variants,
    });
  }

  // Drop screens that were removed from the capture list.
  final expectedNames = {
    for (final screen in _screenDefinitions) '${screen.id}.png',
  };
  for (final entity in screensDir.listSync()) {
    if (entity is File &&
        !expectedNames.contains(entity.uri.pathSegments.last)) {
      entity.deleteSync();
    }
  }

  final gallery = await _composeGallery([
    for (final screen in orderedScreens) defaultImages[screen.id]!,
  ]);
  final galleryBytes = await _encodePng(gallery);
  final galleryWidth = gallery.width;
  final galleryHeight = gallery.height;
  gallery.dispose();
  await File('$_outputDir/gallery.png').writeAsBytes(galleryBytes);

  final manifest = <String, Object?>{
    'viewport': {
      'width': _screenSize.width.toInt(),
      'height': _screenSize.height.toInt(),
      'pixelRatio': _pixelRatio,
    },
    'grid': {
      'file': 'gallery.png',
      'columns': _columns,
      'width': galleryWidth,
      'height': galleryHeight,
      'sha256': sha256.convert(galleryBytes).toString(),
    },
    'categories': [
      for (final category in _galleryCategories)
        {'id': category.id, 'label': category.label},
    ],
    'themes': [
      for (final theme in _galleryThemes)
        {'id': theme.id, 'label': theme.label},
    ],
    'themeModes': [for (final mode in _galleryModes) mode.name],
    'defaultVariant': 'material-dark',
    'screens': screenEntries,
  };

  await File(
    '$_outputDir/manifest.json',
  ).writeAsString('${const JsonEncoder.withIndent('  ').convert(manifest)}\n');
}

Future<Uint8List> _encodePng(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) {
    throw StateError('Could not encode the rendered image as PNG.');
  }
  return data.buffer.asUint8List();
}

/// Loads Roboto and Material Icons from the Flutter SDK, because widget tests
/// otherwise paint every glyph as an empty box.
Future<void> _loadSdkFonts() async {
  final fontsDir = _findMaterialFontsDir();
  if (fontsDir == null) {
    throw StateError(
      'Could not locate the Flutter SDK material_fonts directory. Set '
      'FLUTTER_ROOT and try again (resolved executable: '
      '${Platform.resolvedExecutable}).',
    );
  }

  // SDK font file names differ by platform (lowercase on Windows, PascalCase
  // on Linux/macOS), so match case-insensitively.
  final files = fontsDir.listSync().whereType<File>().toList(growable: false);

  File? find(String name) {
    final lower = name.toLowerCase();
    for (final file in files) {
      if (file.uri.pathSegments.last.toLowerCase() == lower) return file;
    }
    return null;
  }

  final robotoFiles = [
    find('roboto-regular.ttf'),
    find('roboto-medium.ttf'),
    find('roboto-bold.ttf'),
    find('roboto-italic.ttf'),
  ].whereType<File>().toList();

  if (robotoFiles.isEmpty) {
    throw StateError(
      'No Roboto fonts found in ${fontsDir.path}. '
      'Found ${files.length} files instead.',
    );
  }

  final roboto = FontLoader('Roboto');
  for (final file in robotoFiles) {
    final bytes = await file.readAsBytes();
    roboto.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await roboto.load();

  final iconFile = find('materialicons-regular.otf');
  if (iconFile == null) {
    throw StateError('Material Icons font not found in ${fontsDir.path}.');
  }

  final icons = FontLoader('MaterialIcons');
  final bytes = await iconFile.readAsBytes();
  icons.addFont(Future.value(ByteData.sublistView(bytes)));
  await icons.load();
}

Directory? _findMaterialFontsDir() {
  final separator = Platform.pathSeparator;
  final candidates = <Directory>[];

  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    candidates.add(
      Directory(
        '$flutterRoot${separator}bin${separator}cache$separator'
        'artifacts${separator}material_fonts',
      ),
    );
  }

  // Walk up from the running dart/flutter_tester binary looking for the SDK's
  // artifacts directory.
  var current = File(Platform.resolvedExecutable).parent;
  for (var depth = 0; depth < 10; depth++) {
    for (final suffix in [
      'bin${separator}cache${separator}artifacts${separator}material_fonts',
      'cache${separator}artifacts${separator}material_fonts',
      'artifacts${separator}material_fonts',
      'material_fonts',
    ]) {
      candidates.add(Directory('${current.path}$separator$suffix'));
    }
    final parent = current.parent;
    if (parent.path == current.path) break;
    current = parent;
  }

  for (final directory in candidates) {
    if (directory.existsSync()) return directory;
  }
  return null;
}
