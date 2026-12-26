# AGENTS.md

Peluna is a local-only Flutter diary app. Keep it offline: no accounts, cloud sync, analytics, or ads. Android is the release target; Chrome is the fast dev target.

## Commands

```sh
flutter pub get --enforce-lockfile  # CI install mode
flutter run -d chrome               # preview without Android SDK
flutter test                        # full suite
flutter test test/week_start_test.dart
flutter test test/week_start_test.dart --plain-name "HomePage calendar"
flutter analyze --no-fatal-infos    # CI command
dart run build_runner build         # after Hive model/adapter changes
flutter test tool/generate_gallery.dart  # regenerate README gallery
```

CI pins Flutter 3.50.0 (Dart 3.14) and uses the committed lockfile. `flutter analyze` already reports many `deprecated_member_use` infos; do not mass-migrate them as part of unrelated work.

## Dependencies

- Agents may add or remove any package from pub.dev when the task needs it. Prefer `flutter pub add <package>` / `flutter pub remove <package>` and commit both `pubspec.yaml` and `pubspec.lock`; CI installs with `--enforce-lockfile`.

## Terminology

- Peluna is a score-based diary: the daily `-2..2` rating is always called a **score**, never a mood. `Diary.score` is Hive field index `2`; do not change that index. Old backups and settings may still use the legacy `mood` / `show_calendar_mood` keys, which `Diary.fromJson` and `SettingsRepository` accept as fallbacks.

## UI conventions

- Show snackbars through `AppSnackBar.show` / `AppSnackBar.showWith` in `lib/views/widgets/app_snack_bar.dart`. They share one floating style and duration; do not build `SnackBar` directly.
- Tags use `TagPill` in both the diary editor and the tags page so the pill radius, padding, and colors stay identical.
- The analytics page is intentionally animation-free. Keep the net score static instead of counting up.
- The cumulative chart connects daily points with straight segments. Do not smooth it with cubic curves: they overshoot the top tick and get clipped flat at the canvas edge.
- Score colors stay semantic green→red in every theme. Do not let a theme's accent color replace them.

## Themes

- Themes are declared as `ThemeSpec` objects in `lib/config/themes/` and registered in `AppThemes.all` (`lib/config/themes/app_themes.dart`). Never hardcode a `ThemeData` in a page; build it from the active spec.
- A spec exposes preset options only (`ThemeOption.color` / `ThemeOption.choice`) and must fill missing values with defaults in `normalize`. Do not add arbitrary color pickers.
- Customizations are stored per theme in `ThemeSettings.overrides` (`theme_overrides` as JSON), so switching themes preserves each setup. Every theme screen must keep a reset action.
- `lib/app.dart` builds the live light/dark themes from the selected spec. `AppTheme.light` / `AppTheme.dark` in `lib/config/theme.dart` remain the Material defaults and are asserted by `test/app_bar_alignment_test.dart`.
- Catppuccin and Nord share `paletteTheme`; Material keeps stock component themes apart from the flat app bar. Every theme keeps the app bar the same color as the page with no surface tint or scrolled-under elevation, so the header never changes color between gallery captures or while a list scrolls. Keep `appBarTheme.centerTitle` false for every theme.

## App lock

- `AppLockNotifier` in `lib/providers/security_providers.dart` is the source of truth. It reads/writes the settings box through `SettingsRepository`; UI code must not touch lock keys directly.
- Credentials are PBKDF2-HMAC-SHA256 hashes (random salt, 120k iterations) produced by `lib/security/credential_hasher.dart`. Do not store the PIN/password in plain text and do not add a recovery path; a forgotten credential means the lock cannot be removed.
- `LockGate` wraps the router through `MaterialApp.router(builder:)` and uses `Offstage` so router state survives unlocking. Cold start starts locked; returning from the background relocks only after the saved `autoLockSeconds` grace period.
- Five failed attempts start an exponential lockout. Keep the failure counter and `lockoutUntil` persisted so restarting the app does not reset them.
- Biometrics use `local_auth` behind `BiometricService`; web and desktop hide the option. Never call the plugin from tests directly; override `biometricServiceProvider` / `biometricAvailabilityProvider`.
- Android needs `FlutterFragmentActivity` (`MainActivity.kt`), `USE_BIOMETRIC` in the manifest, and AppCompat parents in `values/styles.xml` + `values-night/styles.xml` with the `androidx.appcompat` dependency. Keep all four in place or biometric prompts crash on older Android versions.
- Peluna's lock covers the app; diary files stay unencrypted on disk. Do not claim otherwise in the UI.

## Wiring

- `lib/main.dart` opens the `diaries` and `settings` Hive boxes and overrides `diaryRepositoryProvider` / `settingsRepositoryProvider`. Those providers throw until overridden, so widget tests must use `HiveTestHarness` or provide equivalent overrides.
- `DiaryRepository` is the only layer that touches the diaries box. Entries are keyed by `dateToString(date)` (`yyyy-MM-dd`). `clear()` intentionally compacts the box so deleted text does not linger on disk.
- Hive adapters are generated from `lib/config/hive/hive_adapters.dart`. Never hand-edit `*.g.dart` or `*.g.yaml`; run build_runner after changing `Diary` or the adapter spec.
- `diaryRevisionProvider` is an incrementing int, not a stream, because Riverpod skips equal states. New providers that must react to box changes should watch it.
- `Diary.fromJson` intentionally throws when `date` is missing or invalid. Do not restore a `DateTime.now()` fallback; it used to overwrite today's entry during imports.
- `lib/config/router.dart` is a 3-branch shell (`/`, `/analytics`, `/settings`); search, the diary editor, tags, theme pages, and security settings are root-navigator routes (`/search`, `/diary`, `/diary/tags`, `/settings/theme`, `/settings/theme/:themeId`, `/settings/security`).
- `HomeCalendar` (`lib/views/widgets/home_calendar.dart`) renders full-bleed Week, Month (current-month days only, no outside days), and Year views via `calendarViewModeProvider` + `focusedDateProvider`: the Home AppBar shows the live date (tapping zooms to/from Year view), and swiping vertically in the blank area below the calendar (or tapping the grabber handle) toggles Month ↔ Week.
- Diary search logic lives in `lib/search/diary_search.dart` (`searchDiaries`) with live providers in `lib/providers/search_providers.dart` and UI in `lib/views/pages/search_page.dart` (with a dedicated searchable `# Tags` picker sheet sorted by usage count via `tagCountsProvider`). The Search button sits to the left of the hide/show score toggle on the Home AppBar.
- Display date formatting is controlled by `dateFormatProvider` (`DateFormatOption`, defaulting to `YYYY-MM-DD`) in Settings → Appearance; Hive storage keys always remain ISO `yyyy-MM-dd`.
- `DiaryPage` intentionally blocks swipes to days without entries (except the day it opened on) and auto-saves modified days when leaving. Backing out of an untouched empty day pops without creating a blank entry; preserve this and the custom horizontal drag handling.
- `nowProvider` is the single clock source across the app (`analyticsTodayProvider` derives from it). Use `ref.read(nowProvider)()` / `ref.watch(nowProvider)()` instead of `DateTime.now()` so tests and screenshot generators stay deterministic.
- Shared calendar date math (`dateOnly`, `addDays`, `daysInclusive`, `dateToString`, `weekdayShortName`) lives in `lib/utils/utils.dart`. Use `Score.format` and `Weather.iconFor` from `lib/config/constant.dart` instead of indexing arrays directly.
- Settings are grouped into `SettingsSection` cards (`Appearance`, `Security`, `Data`, `About`) with `SettingsTile` rows from `lib/views/widgets/settings_section.dart`. Put new settings in the matching section, or add a new section/card, instead of a flat list of tiles. Keep multi-step dialog flows in `lib/views/widgets/data_actions.dart` / `security_actions.dart` instead of crowding `settings_page.dart`. The “Check for Updates” row in About stays gated by `supportsAppUpdatesProvider`.
- Updates only check GitHub and open the release page in the browser. Do not reintroduce `REQUEST_INSTALL_PACKAGES`, FileProvider APK sharing, or an in-app package installer: Play Protect flags that self-update pattern as harmful.
- Update checks are manual only. Do not add startup or background update checks: Peluna stays offline until the user taps a link. Public URLs live in `lib/config/app_links.dart`.

## Tests

- Use `HiveTestHarness` from `test/support/test_harness.dart`. It opens memory-backed boxes with `bytes: Uint8List(0)`; real Hive file writes inside widget tests do not resolve. Its `wrap` helper accepts extra Riverpod overrides for fakes.
- Seed or mutate Hive inside `tester.runAsync`, then `await tester.pump()` (often followed by another pump or a short duration) so the change stream updates Riverpod.
- `theme_test.dart` covers the theme catalog, persistence, picker, and reset. `security_test.dart` uses a fake `CredentialHasher` and the real `LockGate`; keep PBKDF2 out of widget tests because 120k iterations make them slow.
- `flutter test` only runs `test/`; the gallery generator lives in `tool/` and must be run explicitly.

## Gallery

- `_gallery/gallery.png` is generated from real widgets by `tool/generate_gallery.dart`; never edit it by hand. Add, remove, or reorder screens in that file.
- The same generator writes one PNG per screen to `_gallery/screens/<id>.png` plus `_gallery/manifest.json`; the landing page uses those instead of cropping the composite. Keep screen ids stable once the site references them.
- It also captures the diary and analytics screens in every app theme and brightness: Material, Catppuccin, and Nord in light and dark (`_gallery/themes/<theme>-<mode>/<id>.png`). The manifest lists `themes`, `themeModes`, `defaultVariant`, and a `variants` map per screen. Settings screens stay on Material dark and have no variants. The website gallery switches between these variants when the visitor picks a theme.
- The manifest groups screens by `category` (`diary`, `analytics`, `settings`) and lists the category labels in display order. Keep the README and website grouped the same way when adding screens.
- The Gallery workflow reruns the generator on `main` for changes under `lib/`, `tool/generate_gallery.dart`, or pubspec, then commits the images and manifest. Expect a bot commit after such a push and `git pull --ff-only` before continuing.
- CI renders on Linux, so its images can differ slightly from a local render; the bot commit is the authoritative version.

## Landing hero

- `tool/generate_landing_hero.dart` renders the real home screen at 390×844 @2x with a pinned Nov 10–17, 2026 fixture into `build/landing/` (`home.png`, `og.png`, `manifest.json`) plus six theme captures in `build/landing/themes/` (`material`, `catppuccin`, and `nord` in light and dark). Run `flutter test tool/generate_landing_hero.dart`.
- The pinned date is intentional: it makes a byte-level image diff mean "the home page UI changed". Without it, the rolling calendar would make every release look changed. `nowProvider` exists so the generator can pin "today" as well.
- The `publish-hero` job in `android-release.yml` runs after a successful `v*` release, regenerates the gallery, and pushes the hero, OG image, theme screenshots, and gallery assets to `hingjasontech/peluna-website` only when the rendered assets or the app version changed. The `SITE_REPO` repository variable and `SITE_DEPLOY_KEY` secret are configured; the site repo is connected to Cloudflare, so its default branch redeploys automatically.
- Never hand-edit the published hero; change the widget or the fixture and regenerate.

## Releases

- A push to `main` never releases. The Android workflow runs only for `v*` tags (or manual dispatch of an existing tag).
- Release flow: bump `version` in `pubspec.yaml` to `X.Y.Z+N`, commit and push `main`, then push tag `vX.Y.Z`. The tag must match the version name or CI fails.
- CI creates `android/key.properties` and the `.p12` keystore from repository secrets. Local release builds without those files fall back to debug signing.
- Full steps and secret names: `CONTRIBUTING.md`.
