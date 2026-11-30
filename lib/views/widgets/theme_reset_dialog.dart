import 'package:flutter/material.dart';

import 'package:peluna/config/themes/theme_spec.dart';

/// Asks before discarding a theme's customizations.
Future<bool> confirmThemeReset(BuildContext context, ThemeSpec spec) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Reset theme'),
      content: Text(
        'Restore ${spec.label} to its original colors and options?\n\n'
        'Your other themes are not affected.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Reset'),
        ),
      ],
    ),
  );

  return confirmed ?? false;
}
