import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/utils/utils.dart';
import 'package:peluna/views/widgets/app_snack_bar.dart';

/// Exports all diaries as a plaintext JSON backup after confirming with the user.
Future<void> exportDiaries(BuildContext context, WidgetRef ref) async {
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
    final today = ref.read(nowProvider)();
    final fileName = 'peluna_diaries_${dateToString(today)}.json';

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

/// Picks a JSON backup, validates it once, confirms with the user, and imports it.
Future<void> importDiaries(BuildContext context, WidgetRef ref) async {
  try {
    final pickedFile = await FilePicker.pickFile(
      dialogTitle: 'Import Diaries',
      type: FileType.custom,
      allowedExtensions: ['json'],
    );

    if (pickedFile == null) return;

    final bytes = await pickedFile.readAsBytes();
    if (bytes.isEmpty) {
      if (context.mounted) {
        AppSnackBar.show(context, 'Selected file is empty.');
      }
      return;
    }

    final backup = ref.read(diaryBackupServiceProvider);
    final parsed = backup.parseFromJsonString(utf8.decode(bytes));

    if (!context.mounted) return;

    final count = parsed.length;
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

    final importedCount = await backup.importDiaries(parsed);

    if (context.mounted) {
      AppSnackBar.show(
        context,
        'Successfully imported $importedCount '
        '${importedCount == 1 ? 'diary' : 'diaries'}!',
      );
    }
  } catch (e) {
    if (context.mounted) {
      AppSnackBar.show(context, 'Failed to import: $e');
    }
  }
}

/// Confirms and wipes every saved diary entry from local storage.
Future<void> clearAllDiaries(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Are you sure?'),
      content: const Text('This will clear all your diaries.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Yes'),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  await ref.read(diaryRepositoryProvider).clear();
  AppSnackBar.showWith(messenger, 'All diaries cleared.');
}
