import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:peluna/models/date_format_option.dart';
import 'package:peluna/models/theme_settings.dart';
import 'package:peluna/models/week_start.dart';
import 'package:peluna/providers/security_providers.dart';
import 'package:peluna/providers/settings_providers.dart';
import 'package:peluna/providers/theme_providers.dart';
import 'package:peluna/views/widgets/about_settings_section.dart';
import 'package:peluna/views/widgets/app_snack_bar.dart';
import 'package:peluna/views/widgets/data_actions.dart';
import 'package:peluna/views/widgets/date_format_menu_widget.dart';
import 'package:peluna/views/widgets/security_actions.dart';
import 'package:peluna/views/widgets/settings_section.dart';
import 'package:peluna/views/widgets/theme_mode_menu_widget.dart';
import 'package:peluna/views/widgets/week_start_menu_widget.dart';

/// Identifies the score visibility switch in widget tests.
const Key showScoreOnCalendarSwitchKey = Key('show-scores-on-calendar-switch');

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weekStart = ref.watch(weekStartProvider);
    final dateFormat = ref.watch(dateFormatProvider);
    final showScore = ref.watch(showCalendarScoreProvider);
    final themeMode = ref.watch(themeModeProvider);
    final themeSettings = ref.watch(themeSettingsProvider);
    final lock = ref.watch(appLockProvider);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                SettingsSection(
                  title: 'Appearance',
                  children: [
                    SettingsTile(
                      title: 'Theme Mode',
                      icon: Icons.brightness_6_outlined,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(themeMode.label),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () => _pickThemeMode(context, ref),
                    ),
                    SettingsTile(
                      title: 'Theme',
                      icon: Icons.palette_outlined,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(themeSettings.spec.label),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () => context.push('/settings/theme'),
                    ),
                    SettingsTile(
                      title: 'Start of Week',
                      icon: Icons.calendar_view_week_outlined,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(weekStart.label),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () => _pickWeekStart(context, ref),
                    ),
                    SettingsTile(
                      title: 'Date Format',
                      icon: Icons.calendar_today_outlined,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(dateFormat.label),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () => _pickDateFormat(context, ref),
                    ),
                    SettingsTile(
                      title: 'Show Scores on Calendar',
                      icon: Icons.visibility_outlined,
                      trailing: Switch(
                        key: showScoreOnCalendarSwitchKey,
                        value: showScore,
                        onChanged: (value) => ref
                            .read(showCalendarScoreProvider.notifier)
                            .setVisible(value),
                      ),
                      onTap: () => ref
                          .read(showCalendarScoreProvider.notifier)
                          .setVisible(!showScore),
                    ),
                  ],
                ),
                SettingsSection(
                  title: 'Security',
                  children: [
                    SettingsTile(
                      title: 'App Lock',
                      subtitle: lock.enabled
                          ? 'On · ${lock.method.label}'
                                '${lock.biometricEnabled ? ' · Biometrics' : ''}'
                          : 'Off',
                      icon: Icons.lock_outline,
                      trailing: Switch(
                        value: lock.enabled,
                        onChanged: (value) {
                          if (value) {
                            enableAppLock(context, ref);
                          } else {
                            disableAppLock(context, ref);
                          }
                        },
                      ),
                      onTap: () => lock.enabled
                          ? context.push('/settings/security')
                          : enableAppLock(context, ref),
                    ),
                    if (lock.enabled)
                      SettingsTile(
                        title: 'Security Settings',
                        icon: Icons.shield_outlined,
                        onTap: () => context.push('/settings/security'),
                      ),
                  ],
                ),
                SettingsSection(
                  title: 'Data',
                  children: [
                    SettingsTile(
                      title: 'Export Diaries',
                      icon: Icons.file_upload_outlined,
                      onTap: () => exportDiaries(context, ref),
                    ),
                    SettingsTile(
                      title: 'Import Diaries',
                      icon: Icons.file_download_outlined,
                      onTap: () => importDiaries(context, ref),
                    ),
                    SettingsTile(
                      title: 'Clear All Diaries',
                      icon: Icons.delete_outline,
                      danger: true,
                      onTap: () => clearAllDiaries(context, ref),
                    ),
                  ],
                ),
                const AboutSettingsSection(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _pickThemeMode(BuildContext context, WidgetRef ref) async {
  final selected = await showDialog<ThemeMode>(
    context: context,
    builder: (_) => ThemeModeMenuWidget(selected: ref.read(themeModeProvider)),
  );

  if (selected == null) return;

  await ref.read(themeModeProvider.notifier).select(selected);

  if (context.mounted) {
    AppSnackBar.show(context, 'Theme mode: ${selected.label}');
  }
}

Future<void> _pickWeekStart(BuildContext context, WidgetRef ref) async {
  final selected = await showDialog<WeekStart>(
    context: context,
    builder: (_) => WeekStartMenuWidget(selected: ref.read(weekStartProvider)),
  );

  if (selected == null) return;

  await ref.read(weekStartProvider.notifier).select(selected);

  if (context.mounted) {
    AppSnackBar.show(context, 'Week starts on ${selected.label}');
  }
}

Future<void> _pickDateFormat(BuildContext context, WidgetRef ref) async {
  final selected = await showDialog<DateFormatOption>(
    context: context,
    builder: (_) =>
        DateFormatMenuWidget(selected: ref.read(dateFormatProvider)),
  );

  if (selected == null) return;

  await ref.read(dateFormatProvider.notifier).select(selected);

  if (context.mounted) {
    AppSnackBar.show(context, 'Date format: ${selected.label}');
  }
}
