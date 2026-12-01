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

import 'package:peluna/app.dart';
import 'package:peluna/config/hive/hive_adapters.dart';
import 'package:peluna/config/router.dart';
import 'package:peluna/data/diary_repository.dart';
import 'package:peluna/data/settings_repository.dart';
import 'package:peluna/models/diary_model.dart';
import 'package:peluna/models/security_settings.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/security_providers.dart';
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

/// One captured screen, named so the landing page can use it on its own.
typedef _GalleryScreen = ({
  String id,
  String title,
  String category,
  ui.Image image,
});

/// The categories the site and README use to group the gallery.
typedef _GalleryCategory = ({String id, String label});

const List<_GalleryCategory> _galleryCategories = [
  (id: 'diary', label: 'Diary'),
  (id: 'analytics', label: 'Analytics'),
  (id: 'appearance', label: 'Appearance'),
  (id: 'security', label: 'Security'),
  (id: 'settings', label: 'Settings'),
];

void main() {
  testWidgets('generates the README gallery and landing screens', (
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
    final screens = <_GalleryScreen>[];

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

      Future<void> snap(String id, String title, String category) async {
        final image = await tester.runAsync(() async {
          final boundary =
              captureKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          return boundary.toImage(pixelRatio: _pixelRatio);
        });
        screens.add((id: id, title: title, category: category, image: image!));
      }

      // App lock: the app starts locked, so the first screen is the PIN pad.
      await snap('app-lock', 'App lock', 'security');
      for (final digit in ['1', '2', '3', '4']) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      // Home: calendar with scores and the selected day's diary card.
      await snap('home', 'Home calendar', 'diary');

      // Home: score circles hidden with the eye button.
      await tester.tap(find.byIcon(Icons.visibility));
      await tester.pumpAndSettle();
      await tester.pump(_snackBarWait);
      await tester.pumpAndSettle();
      await snap('home-scores-hidden', 'Scores hidden', 'diary');

      await tester.tap(find.byIcon(Icons.visibility_off));
      await tester.pumpAndSettle();
      await tester.pump(_snackBarWait);
      await tester.pumpAndSettle();

      // Diary editor for today.
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await snap('diary', 'Diary editor', 'diary');

      // Score picker.
      await tester.tap(find.byIcon(Icons.score));
      await tester.pumpAndSettle();
      await snap('score-picker', 'Score picker', 'diary');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Weather picker.
      await tester.tap(find.byIcon(Icons.sunny));
      await tester.pumpAndSettle();
      await snap('weather-picker', 'Weather picker', 'diary');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Tags editor.
      await tester.tap(find.byIcon(Icons.tag));
      await tester.pumpAndSettle();
      await snap('tags', 'Tags editor', 'diary');

      // Back to the diary, then home.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.pump(_snackBarWait);
      await tester.pumpAndSettle();

      // Settings.
      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/github_mark.png'),
          tester.element(find.byType(SettingsPage)),
        ),
      );
      await tester.pumpAndSettle();
      await snap('settings', 'Settings', 'settings');

      // Start of Week picker.
      await tester.tap(find.text('Start of Week'));
      await tester.pumpAndSettle();
      await snap('week-start', 'Start of week', 'settings');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Theme picker, one theme's customization, and the security settings.
      router.go('/settings/theme');
      await tester.pumpAndSettle();
      await snap('themes', 'Theme picker', 'appearance');

      router.go('/settings/theme/catppuccin');
      await tester.pumpAndSettle();
      await snap('theme-customize', 'Theme customization', 'appearance');

      router.go('/settings/security');
      await tester.pumpAndSettle();
      await snap('security', 'Security settings', 'security');

      // Analytics: lifetime summary, then a trailing range.
      router.go('/analytics');
      await tester.pumpAndSettle();
      await snap('analytics', 'Analytics', 'analytics');

      await tester.tap(find.text('Lifetime'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('28D'));
      await tester.pumpAndSettle();
      await snap('analytics-28-days', '28-day range', 'analytics');

      // Analytics: calendar and score mix below the fold.
      await tester.drag(find.byType(ListView).first, const Offset(0, -760));
      await tester.pumpAndSettle();
      await snap('analytics-calendar', 'Analytics calendar', 'analytics');

      router.go('/');
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        final gallery = await _composeGallery([
          for (final screen in screens) screen.image,
        ]);
        await _writeGallery(screens, gallery);
        gallery.dispose();
      });
    } finally {
      for (final screen in screens) {
        screen.image.dispose();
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

/// Writes the composed grid, one PNG per screen, and a manifest the landing
/// page can use to place screens individually without hard-coding the order.
Future<void> _writeGallery(
  List<_GalleryScreen> screens,
  ui.Image gallery,
) async {
  final screensDir = Directory(_screensDir);
  screensDir.createSync(recursive: true);

  final categoryIds = {for (final category in _galleryCategories) category.id};
  final categoryOrder = {
    for (var index = 0; index < _galleryCategories.length; index++)
      _galleryCategories[index].id: index,
  };
  for (final screen in screens) {
    if (!categoryIds.contains(screen.category)) {
      throw StateError(
        'Unknown gallery category "${screen.category}" for ${screen.id}.',
      );
    }
  }

  // The manifest is the site's source of truth, so keep it grouped by category
  // while preserving the capture order inside each category.
  final captureOrder = {
    for (var index = 0; index < screens.length; index++)
      screens[index].id: index,
  };
  final orderedScreens = [...screens]
    ..sort((a, b) {
      final byCategory =
          (categoryOrder[a.category] ?? _galleryCategories.length) -
          (categoryOrder[b.category] ?? _galleryCategories.length);
      if (byCategory != 0) return byCategory;
      return (captureOrder[a.id] ?? 0) - (captureOrder[b.id] ?? 0);
    });

  final screenEntries = <Map<String, Object?>>[];
  for (final screen in orderedScreens) {
    final bytes = await _encodePng(screen.image);
    await File('$_screensDir/${screen.id}.png').writeAsBytes(bytes);
    screenEntries.add({
      'id': screen.id,
      'title': screen.title,
      'category': screen.category,
      'file': 'screens/${screen.id}.png',
      'width': screen.image.width,
      'height': screen.image.height,
      'sha256': sha256.convert(bytes).toString(),
    });
  }

  // Drop screens that were removed from the capture list.
  final expectedNames = {for (final screen in screens) '${screen.id}.png'};
  for (final entity in screensDir.listSync()) {
    if (entity is File &&
        !expectedNames.contains(entity.uri.pathSegments.last)) {
      entity.deleteSync();
    }
  }

  final galleryBytes = await _encodePng(gallery);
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
      'width': gallery.width,
      'height': gallery.height,
      'sha256': sha256.convert(galleryBytes).toString(),
    },
    'categories': [
      for (final category in _galleryCategories)
        {'id': category.id, 'label': category.label},
    ],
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
