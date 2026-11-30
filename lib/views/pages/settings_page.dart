import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:peluna/models/theme_settings.dart';
import 'package:peluna/models/week_start.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/security_providers.dart';
import 'package:peluna/providers/settings_providers.dart';
import 'package:peluna/providers/theme_providers.dart';
import 'package:peluna/utils/utils.dart';
import 'package:peluna/views/widgets/about_settings_section.dart';
import 'package:peluna/views/widgets/app_snack_bar.dart';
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
                      onTap: () => _exportDiaries(context, ref),
                    ),
                    SettingsTile(
                      title: 'Import Diaries',
                      icon: Icons.file_download_outlined,
                      onTap: () => _importDiaries(context, ref),
                    ),
                    SettingsTile(
                      title: 'Clear All Diary',
                      icon: Icons.delete_outline,
                      danger: true,
                      onTap: () => _clearAllDiaries(context, ref),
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

  ref.read(themeModeProvider.notifier).select(selected);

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

  ref.read(weekStartProvider.notifier).select(selected);

  if (context.mounted) {
    AppSnackBar.show(context, 'Week starts on ${selected.label}');
  }
}

Future<void> _exportDiaries(BuildContext context, WidgetRef ref) async {
  final backup = ref.read(diaryBackupServiceProvider);

  if (backup.isEmpty) {
    AppSnackBar.show(context, 'No diaries to export.');
    return;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Export Diaries'),
      content: const Text(
        'This backup is unencrypted plaintext — anyone with the file can read '
        'every entry.\n\n'
        'Only share it somewhere you trust.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Export'),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;

  try {
    final exportList = backup.exportToJson();
    final jsonString = const JsonEncoder.withIndent('  ').convert(exportList);
    final bytes = Uint8List.fromList(utf8.encode(jsonString));
    final fileName = 'peluna_diaries_${dateToString(DateTime.now())}.json';

    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'application/json', name: fileName),
          ],
          subject: 'Peluna Diaries Backup',
        ),
      );

      if (context.mounted && result.status != ShareResultStatus.dismissed) {
        AppSnackBar.show(context, 'Exported ${exportList.length} diaries.');
      }
    } else {
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Export Diaries',
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/json',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (uri != null && context.mounted) {
        AppSnackBar.show(context, 'Exported ${exportList.length} diaries.');
      }
    }
  } catch (e) {
    if (context.mounted) {
      AppSnackBar.show(context, 'Export failed: $e');
    }
  }
}

Future<void> _importDiaries(BuildContext context, WidgetRef ref) async {
  try {
    final pickedFile = await FilePicker.pickFile(
      dialogTitle: 'Import Diaries',
      type: FileType.custom,
      allowedExtensions: ['json'],
    );

    if (pickedFile == null) {
      return;
    }

    final bytes = await pickedFile.readAsBytes();
    if (bytes.isEmpty) {
      if (context.mounted) {
        AppSnackBar.show(context, 'Selected file is empty.');
      }
      return;
    }

    final jsonContent = utf8.decode(bytes);
    final count = _countEntries(jsonDecode(jsonContent));

    if (count == 0) {
      if (context.mounted) {
        AppSnackBar.show(context, 'No valid diary entries found in file.');
      }
      return;
    }

    if (!context.mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Import Diaries'),
        content: Text(
          'Found $count diary ${count == 1 ? 'entry' : 'entries'} in file.\n\n'
          'Existing entries for matching dates will be replaced. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Import'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final importedCount = await ref
        .read(diaryBackupServiceProvider)
        .importFromJsonString(jsonContent);

    if (context.mounted) {
      AppSnackBar.show(
        context,
        'Successfully imported $importedCount diaries!',
      );
    }
  } catch (e) {
    if (context.mounted) {
      AppSnackBar.show(context, 'Failed to import: $e');
    }
  }
}

void _clearAllDiaries(BuildContext context, WidgetRef ref) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Are you sure?'),
      content: const Text('This will clear all your diaries.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            Navigator.of(dialogContext).pop();
            await ref.read(diaryRepositoryProvider).clear();
            AppSnackBar.showWith(messenger, 'All diaries cleared.');
          },
          child: const Text('Yes'),
        ),
      ],
    ),
  );
}

int _countEntries(dynamic decoded) {
  if (decoded is List) {
    return decoded.length;
  }
  if (decoded is Map && decoded['diaries'] is List) {
    return (decoded['diaries'] as List).length;
  }
  if (decoded is Map) {
    return 1;
  }
  return 0;
}
