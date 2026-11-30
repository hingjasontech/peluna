import 'package:flutter/material.dart';

import 'package:peluna/models/theme_settings.dart';

/// Dialog that lets the user follow the system theme or force light/dark.
///
/// Pops the chosen [ThemeMode], or `null` when cancelled.
class ThemeModeMenuWidget extends StatefulWidget {
  const ThemeModeMenuWidget({super.key, required this.selected});

  final ThemeMode selected;

  @override
  State<ThemeModeMenuWidget> createState() => _ThemeModeMenuWidgetState();
}

class _ThemeModeMenuWidgetState extends State<ThemeModeMenuWidget> {
  late ThemeMode _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.selected;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Theme Mode'),
      content: SizedBox(
        width: double.maxFinite,
        child: RadioGroup<ThemeMode>(
          groupValue: _selected,
          onChanged: (value) {
            if (value != null) setState(() => _selected = value);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in ThemeMode.values)
                RadioListTile<ThemeMode>(
                  minVerticalPadding: 12,
                  value: mode,
                  title: Text(mode.label),
                ),
            ],
          ),
        ),
      ),
      actions: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ],
    );
  }
}
